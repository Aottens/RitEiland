import Foundation

public enum Trainertoestand: Equatable, Sendable {
    case los
    case verbinden
    case verbonden
    /// Verbinden lukt niet. Behalve bij `nietGeschikt` blijft de app het proberen.
    case fout(Trainerfout)
}

/// Een trainer die via FTMS het doel volgt.
///
/// Vraagt pas om de besturing bij het eerste doel. Alleen verbinden neemt de
/// trainer dus niet over van een andere app. Alleen een rit die stopte terwijl
/// de trainer weg was, stuurt na het verbinden nog zijn rustdoel.
public actor FtmsTrainer: Trainer {
    public struct Limieten: Sendable {
        /// Zo lang mag aansluiten duren, inclusief zoeken.
        public var aansluiten = Duration.seconds(15)
        /// Zo lang mag één opdracht duren. De standaard noemt zelf geen getal.
        public var opdracht = Duration.seconds(3)
        /// Wachttijd tussen twee pogingen om te verbinden.
        public var tussenPogingen = Duration.seconds(3)
        /// Een meting die ouder is, telt niet meer.
        public var meting = Duration.seconds(3)
        public init() {}
    }

    private typealias Uitkomst = Result<Void, Trainerfout>

    /// De nieuwste toestand, voor één luisteraar.
    public nonisolated let toestanden: AsyncStream<Trainertoestand>
    private let meldToestand: AsyncStream<Trainertoestand>.Continuation

    public private(set) var isVerbonden = false
    public private(set) var sessie = 0

    private let radio: any Trainerradio
    private let limieten: Limieten
    private let tijd: @Sendable () -> Duration

    private var wilVerbonden = false
    private var toestand = Trainertoestand.los
    private var lus: Task<Void, Never>?
    private var wachtenden: [Int: CheckedContinuation<Uitkomst, Never>] = [:]

    private var heeftBesturing = false
    private var lopend: Lopend?
    private var isBezig = false
    private var rij: [CheckedContinuation<Void, Never>] = []
    private var laatsteNummer = 0

    /// Het rustdoel van een rit die stopte terwijl de trainer weg was.
    private var openstaand: Doelvermogen?
    /// Zo veel pogingen om dat te sturen zijn er nu bezig.
    private var leveringen = 0
    private var wachtOpLevering: [CheckedContinuation<Void, Never>] = []

    private typealias Antwoord = Result<Trainerantwoord.Uitkomst, Trainerfout>

    /// Een opdracht is pas klaar als hij ontvangen is én er een antwoord is. Anders
    /// kan een laat antwoord op het vorige doel tellen voor een doel dat niet aankwam.
    private struct Lopend {
        let nummer: Int
        let code: UInt8
        let klaar: CheckedContinuation<Antwoord, Never>
        var isGeschreven = false
        var uitkomst: Trainerantwoord.Uitkomst?
    }

    private var vermogenFtms: Waarde?
    private var cadansFtms: Waarde?
    private var vermogenLos: Waarde?
    private var cadansmeter = Cadansmeter()

    private struct Waarde {
        let getal: Int
        let op: Duration
    }

    /// - Parameter tijd: de verstreken tijd van een klok, voor de leeftijd van metingen.
    public init(
        radio: any Trainerradio, limieten: Limieten = Limieten(),
        tijd: @escaping @Sendable () -> Duration = FtmsTrainer.systeemtijd()
    ) {
        self.radio = radio
        self.limieten = limieten
        self.tijd = tijd
        (toestanden, meldToestand) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        let berichten = radio.berichten
        Task { [weak self] in
            for await bericht in berichten { await self?.verwerk(bericht) }
        }
    }

    deinit { meldToestand.finish() }

    public static func systeemtijd() -> @Sendable () -> Duration {
        let klok = ContinuousClock()
        let begin = klok.now
        return { begin.duration(to: klok.now) }
    }

    // MARK: Verbinden

    /// Verbindt en blijft dat doen als de verbinding wegvalt, tot `verbreek`.
    public func houdVerbonden() {
        wilVerbonden = true
        guard !isVerbonden else { return }
        if toestand == .los || lus == nil { zet(.verbinden) }
        guard lus == nil else { return }
        lus = Task { [limieten] in
            while wilVerbonden, !isVerbonden {
                radio.sluitAan()
                let uitkomst = await wachtOpAansluiting(limieten.aansluiten)
                guard wilVerbonden, !isVerbonden else { break }
                if case .failure(let fout) = uitkomst {
                    zet(.fout(fout))
                    radio.verbreek()
                    if fout == .nietGeschikt {
                        wilVerbonden = false
                        vergeetOpenstaand()
                        break
                    }
                }
                try? await Task.sleep(for: limieten.tussenPogingen)
            }
            lus = nil
        }
    }

    public func verbind() async throws(Trainerfout) {
        let klok = ContinuousClock()
        let eind = klok.now.advanced(by: limieten.aansluiten)
        while !isVerbonden {
            houdVerbonden()
            let uitkomst = await wachtOpAansluiting(klok.now.duration(to: eind))
            guard case .failure(let fout) = uitkomst else { return }
            // Eén mislukte poging zegt nog niets: er is nog tijd voor een volgende.
            if fout != .onbereikbaar || klok.now >= eind || Task.isCancelled { throw fout }
        }
    }

    public func verbreek() {
        wilVerbonden = false
        vergeetOpenstaand()
        radio.verbreek()
        raakKwijt()
        meldWachtenden(.failure(.nietVerbonden))
        zet(.los)
    }

    /// Stopt ook met wachten als de taak wordt geannuleerd.
    private func wachtOpAansluiting(_ limiet: Duration) async -> Uitkomst {
        laatsteNummer += 1
        let nummer = laatsteNummer
        return await withTaskCancellationHandler {
            await withCheckedContinuation { klaar in
                guard !Task.isCancelled else {
                    klaar.resume(returning: .failure(.onbereikbaar))
                    return
                }
                wachtenden[nummer] = klaar
                Task {
                    try? await Task.sleep(for: limiet)
                    stopWachten(nummer)
                }
            }
        } onCancel: {
            Task { await self.stopWachten(nummer) }
        }
    }

    private func stopWachten(_ nummer: Int) {
        wachtenden.removeValue(forKey: nummer)?.resume(returning: .failure(.onbereikbaar))
    }

    private func meldWachtenden(_ uitkomst: Uitkomst) {
        let alle = wachtenden.values
        wachtenden = [:]
        for klaar in alle { klaar.resume(returning: uitkomst) }
    }

    private func zet(_ nieuw: Trainertoestand) {
        guard toestand != nieuw else { return }
        toestand = nieuw
        meldToestand.yield(nieuw)
    }

    // MARK: Wat er binnenkomt

    func verwerk(_ bericht: Radiobericht) {
        switch bericht {
        case .aangesloten(let functies):
            guard wilVerbonden, !isVerbonden else { return }
            // Niet te lezen? Dan blijkt het vanzelf uit het antwoord op het eerste doel.
            if let functies = functies.flatMap(Trainerfuncties.init), !functies.kanDoelVolgen {
                meldWachtenden(.failure(.nietGeschikt))
                return
            }
            isVerbonden = true
            sessie += 1
            zet(.verbonden)
            meldWachtenden(.success(()))
            if openstaand != nil { lever() }
        case .mislukt(let fout):
            guard !isVerbonden else { return }
            meldWachtenden(.failure(fout))
        case .verbroken:
            guard isVerbonden else { return }
            raakKwijt()
            if wilVerbonden { houdVerbonden() }
        case .geschreven:
            lopend?.isGeschreven = true
            rondAfAlsCompleet()
        case .nietGeschreven:
            rondAf(.failure(.geweigerd))
        case .antwoord(let data):
            // Een laat antwoord op een eerdere opdracht telt niet.
            guard let antwoord = Trainerantwoord(data), antwoord.code == lopend?.code else { return }
            lopend?.uitkomst = antwoord.uitkomst
            rondAfAlsCompleet()
        case .status(let data):
            guard isVerbonden, Ftms.isBesturingKwijt(data) else { return }
            heeftBesturing = false
            // Niet meteen terugpakken: een andere app die dat ook doet, zou de
            // trainer heen en weer laten springen.
            Task {
                try? await Task.sleep(for: limieten.tussenPogingen)
                sessie += 1
            }
        case .fietsdata(let data):
            guard let data = Fietsdata(data) else { return }
            let nu = tijd()
            // Een trainer mag de waardes over meer berichten verdelen.
            if let vermogen = data.vermogen { vermogenFtms = Waarde(getal: vermogen, op: nu) }
            if let cadans = data.cadans { cadansFtms = Waarde(getal: cadans, op: nu) }
        case .vermogensmeting(let data):
            guard let data = Vermogensmeting(data) else { return }
            let nu = tijd()
            vermogenLos = Waarde(getal: data.vermogen, op: nu)
            if let stand = data.trapstand { cadansmeter.verwerk(stand, op: nu) }
        case .hartslagmeting, .knoppen: break
        }
    }

    private func raakKwijt() {
        isVerbonden = false
        heeftBesturing = false
        vermogenFtms = nil
        cadansFtms = nil
        vermogenLos = nil
        cadansmeter = Cadansmeter()
        rondAf(.failure(.nietVerbonden))
    }

    // MARK: Meten

    public func meet() throws(Trainerfout) -> Meting {
        guard isVerbonden else { throw .nietVerbonden }
        let nu = tijd()
        func vers(_ waarde: Waarde?) -> Int? {
            waarde.flatMap { nu - $0.op <= limieten.meting ? $0.getal : nil }
        }
        let vermogenLos = vers(vermogenLos)
        // Welke bron de trainer gebruikt, is niet zeker. Een 0 in FTMS kan ook
        // "niet ingevuld" zijn, dus dan beslist Cycling Power.
        let uitFtms = vers(cadansFtms)
        let uitTrappers = vermogenLos == nil ? nil : cadansmeter.cadans(op: nu)
        return Meting(
            vermogen: vers(vermogenFtms) ?? vermogenLos,
            cadans: uitFtms.flatMap { $0 > 0 ? $0 : nil } ?? uitTrappers ?? uitFtms)
    }

    // MARK: Sturen

    public func stelDoelIn(_ doel: Doelvermogen) async throws(Trainerfout) {
        // Een trainer kan maar één opdracht tegelijk aan (FTMS 4.16.3).
        await wachtOpBeurt()
        defer { geefBeurtDoor() }
        // Een nieuwe rit gaat voor.
        vergeetOpenstaand()
        try await stuurDoel(doel)
    }

    /// Stuurt het doel meteen als dat kan, en anders na het verbinden. Lukt het
    /// niet, dan gaat het bij de volgende verbinding nog een keer.
    public func stelDoelInZodraVerbonden(_ doel: Doelvermogen) {
        openstaand = doel
        if isVerbonden { lever() }
    }

    /// Wacht tot dat doel er is, ook als de trainer nog terug moet komen.
    /// Weigert hij het terwijl hij verbonden is, dan heeft wachten geen zin.
    public func wachtOpOpenstaandDoel() async {
        guard openstaand != nil, wilVerbonden, !isVerbonden || leveringen > 0 else { return }
        await withCheckedContinuation { wachtOpLevering.append($0) }
    }

    private func lever() {
        leveringen += 1
        Task {
            await wachtOpBeurt()
            // Intussen kan een nieuwe rit een ander doel hebben gestuurd.
            if let doel = openstaand, (try? await stuurDoel(doel)) != nil, openstaand == doel {
                openstaand = nil
            }
            geefBeurtDoor()
            leveringen -= 1
            if openstaand == nil || (isVerbonden && leveringen == 0) { laatWachtendenGaan() }
        }
    }

    private func vergeetOpenstaand() {
        openstaand = nil
        laatWachtendenGaan()
    }

    private func laatWachtendenGaan() {
        let alle = wachtOpLevering
        wachtOpLevering = []
        for klaar in alle { klaar.resume() }
    }

    private func stuurDoel(_ doel: Doelvermogen) async throws(Trainerfout) {
        if !heeftBesturing {
            try await stuur(.vraagBesturing)
            heeftBesturing = true
            do {
                try await stuur(.start)
            } catch where isVerbonden && heeftBesturing {
                // Geen reden om te stoppen. "Mislukt" betekent dat hij al gestart
                // was (FTMS 4.16.2.22), en verder telt alleen of het doel lukt.
            }
        }
        do {
            try await stuur(.doel(doel))
        } catch {
            // De volgende poging begint weer bij het vragen om besturing.
            heeftBesturing = false
            throw error
        }
    }

    private func stuur(_ opdracht: Traineropdracht) async throws(Trainerfout) {
        guard isVerbonden else { throw .nietVerbonden }
        laatsteNummer += 1
        let nummer = laatsteNummer
        // Loopt door als de rit is gestopt: het rustdoel moet dan nog aankomen.
        let antwoord = await withCheckedContinuation { klaar in
            lopend = Lopend(nummer: nummer, code: opdracht.code, klaar: klaar)
            radio.schrijf(opdracht.bericht)
            Task {
                try? await Task.sleep(for: limieten.opdracht)
                if lopend?.nummer == nummer { rondAf(.failure(.geenAntwoord)) }
            }
        }
        let uitkomst = try antwoord.get()
        if uitkomst == .geenBesturing { heeftBesturing = false }
        guard uitkomst == .gelukt else { throw .geweigerd }
    }

    private func rondAfAlsCompleet() {
        if let lopend, lopend.isGeschreven, let uitkomst = lopend.uitkomst {
            rondAf(.success(uitkomst))
        }
    }

    private func rondAf(_ antwoord: Antwoord) {
        guard let klaar = lopend?.klaar else { return }
        lopend = nil
        klaar.resume(returning: antwoord)
    }

    private func wachtOpBeurt() async {
        guard isBezig else {
            isBezig = true
            return
        }
        await withCheckedContinuation { rij.append($0) }
    }

    private func geefBeurtDoor() {
        if rij.isEmpty { isBezig = false } else { rij.removeFirst().resume() }
    }
}
