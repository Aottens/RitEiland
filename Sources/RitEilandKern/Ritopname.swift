import Foundation

/// De .fit is niet geschreven.
public struct Bewaarfout: Error, Equatable {
    public let reden: String
    /// De hele rit staat in het logboek, dus een volgende start kan het opnieuw proberen.
    public let staatInLogboek: Bool
}

/// Zet een rit elke seconde op schijf en maakt er aan het eind een .fit van.
///
/// Het schrijven gebeurt op een eigen wachtrij. Een trage of volle schijf houdt
/// de rit en het aansturen van de trainer dus niet op.
public actor Ritopname {
    private let wachtrij = DispatchSerialQueue(label: "RitEiland.ritopname")
    public nonisolated var unownedExecutor: UnownedSerialExecutor {
        wachtrij.asUnownedSerialExecutor()
    }

    private let map: Ritmap
    private let naam: String
    private let isNagebootst: Bool
    private let tijd: @Sendable () -> Duration
    private let nu: @Sendable () -> Date
    private let bijFout: @Sendable (String?) -> Void

    private var kop: Ritverslag.Kop?
    /// Op dit moment van `tijd` begon de rit.
    private var begin = Duration.zero
    /// Alles blijft ook in het geheugen. Zo komt er zonder logboek toch een .fit.
    private var regels: [Ritverslag.Regel] = []
    /// Het laatste beeld, ook als het nog niet in een regel staat.
    private var laatste: Ritverslag.Regel?
    private(set) var isKlaar = false
    private var bewaard: BewaardeRit?

    private var log: (plek: URL, bestand: Int32)?
    /// Wat nog op schijf moet.
    private var wachtend = Data()
    /// Tot hier is het logboek goed.
    private var goedTot = 0
    private var fout: String?

    init(
        map: Ritmap, naam: String, isNagebootst: Bool, tijd: @escaping @Sendable () -> Duration,
        nu: @escaping @Sendable () -> Date, bijFout: @escaping @Sendable (String?) -> Void
    ) {
        self.map = map
        self.naam = naam
        self.isNagebootst = isNagebootst
        self.tijd = tijd
        self.nu = nu
        self.bijFout = bijFout
    }

    deinit { if let log { close(log.bestand) } }

    /// Legt vast wat er nu gebeurt. Wacht nergens op.
    public nonisolated func verwerk(_ beeld: Ritbeeld, van training: Training) {
        let moment = tijd()
        let datum = nu()
        let gereden = training.duur - beeld.stand.resterendInRit
        wachtrij.async {
            self.assumeIsolated {
                $0.verwerk(beeld, gereden: gereden, op: moment, datum: datum)
            }
        }
    }

    private func verwerk(_ beeld: Ritbeeld, gereden: Duration, op moment: Duration, datum: Date) {
        guard !isKlaar else { return }
        let loopt = !beeld.isPauze && !beeld.stand.isKlaar
        if kop == nil {
            // Voor de eerste trap is er nog geen rit.
            guard loopt else { return }
            // Het eerste beeld kan laat zijn, bijvoorbeeld door een trage trainer.
            begin = moment - gereden
            let echtBegin = datum.addingTimeInterval(-(gereden / .seconds(1)))
            let kop = Ritverslag.Kop(
                naam: naam, begin: Int(echtBegin.timeIntervalSince1970.rounded(.down)),
                tijdzone: TimeZone.current.secondsFromGMT(for: echtBegin), isNagebootst: isNagebootst)
            self.kop = kop
            wachtend = Ritverslag.logregel(kop)
        }
        let regel = Ritverslag.Regel(
            ms: max(laatste?.ms ?? 0, (moment - begin).inMs),
            gereden: max(laatste?.gereden ?? 0, gereden.inMs), loopt: loopt,
            vermogen: beeld.waardes.gemeten, cadans: beeld.waardes.cadans,
            hartslag: beeld.waardes.hartslag)
        laatste = regel
        guard let vorige = regels.last, vorige.loopt == regel.loopt,
            vorige.ms / 1000 == regel.ms / 1000
        else { return noteer(regel) }
    }

    private func noteer(_ regel: Ritverslag.Regel) {
        regels.append(regel)
        wachtend += Ritverslag.logregel(regel)
        werkLogBij()
    }

    private func werkLogBij() {
        guard !wachtend.isEmpty else { return }
        do {
            let bestand = try openLog()
            // Een half geschreven stuk van een vorige poging wordt overschreven.
            try schrijf(wachtend, naar: bestand, vanaf: goedTot)
            guard map.leg(bestand) else { throw Systeemfout() }
            goedTot += wachtend.count
            wachtend = Data()
            meld(nil)
        } catch {
            meld(error.localizedDescription)
        }
    }

    private func openLog() throws -> Int32 {
        if let log { return log.bestand }
        try FileManager.default.createDirectory(at: map.logplek, withIntermediateDirectories: true)
        let plek = map.logplek.appending(path: "\(UUID().uuidString).\(Ritmap.logsoort)")
        // Op slot, zodat herstellen een lopende rit met rust laat. Na een crash
        // haalt macOS het slot er zelf af.
        let bestand = open(plek.path, O_WRONLY | O_CREAT | O_EXCL | O_EXLOCK, 0o600)
        guard bestand >= 0 else { throw Systeemfout() }
        log = (plek, bestand)
        map.legMapVast(map.logplek)
        return bestand
    }

    private func meld(_ nieuw: String?) {
        guard nieuw != fout else { return }
        fout = nieuw
        bijFout(nieuw)
    }

    /// Sluit de rit af en schrijft de .fit. Beelden die daarna komen, tellen niet.
    /// Lukt het niet, dan blijft alles bewaard en kan dit nog een keer.
    ///
    /// - Returns: leeg als er geen seconde is gereden.
    public func rondAf() throws(Bewaarfout) -> BewaardeRit? {
        isKlaar = true
        if let bewaard { return bewaard }
        guard let kop, let laatste else { return nil }
        if regels.last?.loopt == true {
            noteer(
                .init(
                    ms: laatste.ms, gereden: laatste.gereden, loopt: false,
                    vermogen: laatste.vermogen, cadans: laatste.cadans,
                    hartslag: laatste.hartslag))
        } else {
            werkLogBij()
        }
        do {
            bewaard = try map.bewaar(Ritverslag(kop: kop, regels: regels))
        } catch {
            throw Bewaarfout(
                reden: error.localizedDescription,
                staatInLogboek: log != nil && wachtend.isEmpty)
        }
        // De .fit staat er. Het logboek is niet meer nodig.
        if let log {
            unlink(log.plek.path)
            close(log.bestand)
        }
        log = nil
        return bewaard
    }
}

extension Duration {
    fileprivate var inMs: Int { Int((self / .milliseconds(1)).rounded()) }
}
