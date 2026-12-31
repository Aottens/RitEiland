/// Alles wat de vensters tijdens een rit laten zien.
public struct Ritbeeld: Equatable, Sendable {
    public let waardes: EilandWaardes
    /// Leeg als de rit loopt.
    public let pauze: Pauzereden?
    public let stand: Ritstand
    /// Waarom de trainer nu niet meet of het doel niet aanneemt.
    public let trainerfout: Trainerfout?

    public var isPauze: Bool { pauze != nil }
}

/// Speelt een training af op een trainer: stuurt het doel en leest de metingen.
public actor Ritspeler<Tijd: Clock> where Tijd.Duration == Duration {
    private var rit: Rit<Tijd.Instant>
    private let trainer: any Trainer
    private let klok: Tijd
    private let hartslag: @Sendable () -> Int?
    /// Het laatst aangenomen doel, en in welke sessie. Leeg als het opnieuw gestuurd moet worden.
    private var gestuurd: (doel: Doelvermogen, sessie: Int)?
    /// De laatste keer dat het doel niet aankwam.
    private var mislukt: (fout: Trainerfout, sessie: Int, opnieuwVanaf: Tijd.Instant)?
    private var isBegonnen = false
    private var begintInPauze = false

    /// Zo lang wacht de rit na een geweigerd of gemist doel.
    private static var naMislukken: Duration { .seconds(2) }

    /// - Parameter hartslag: de hartslag op dit moment, of leeg. Mag nergens op
    ///   wachten: zo houdt een hartslagmeter de rit en de trainer nooit op.
    public init(
        rit: Rit<Tijd.Instant>, trainer: any Trainer, klok: Tijd,
        hartslag: @escaping @Sendable () -> Int? = { nil }
    ) {
        self.rit = rit
        self.trainer = trainer
        self.klok = klok
        self.hartslag = hartslag
    }

    public func zwaarder() { rit.zwaarder() }
    public func lichter() { rit.lichter() }
    public func zetVerschilTerug() { rit.zetVerschilTerug() }

    /// Schakelt alleen de eigen pauze om. Staat de rit om een andere reden
    /// stil, dan maakt dit er een eigen pauze van, die niet vanzelf eindigt.
    /// Kan ook al voordat de rit begint. Dan begint hij in pauze.
    public func pauzeOfVerder() {
        if !isBegonnen {
            begintInPauze.toggle()
        } else if rit.pauze == .zelf {
            rit.start(op: klok.now)
        } else {
            rit.pauzeer(op: klok.now)
        }
    }

    /// Rijdt de training tot het eind, of tot de taak wordt geannuleerd.
    /// De trainer krijgt daarna in beide gevallen het rustdoel. Is hij dan weg,
    /// dan krijgt hij het zodra hij terug is.
    ///
    /// - Parameter stap: zo vaak wordt er gestuurd, gemeten en getekend.
    public func speel(
        stap: Duration = .milliseconds(250), bijBeeld: @Sendable (Ritbeeld) async -> Void
    ) async throws(Trainerfout) {
        // Gestopt voor het begin: de trainer heeft dan ook geen rustdoel nodig.
        if Task.isCancelled { return }
        try await trainer.verbind()
        isBegonnen = true
        if begintInPauze { rit.pauzeer(op: klok.now) } else { rit.start(op: klok.now) }
        // Wordt er nog niet getrapt, dan is het eerste doel meteen het rustdoel.
        _ = await meet()
        var volgende = klok.now
        while !Task.isCancelled {
            let beeld = await werkBij()
            await bijBeeld(beeld)
            if beeld.stand.isKlaar { break }
            // Na een lange hapering niet alle gemiste stappen inhalen.
            volgende = max(volgende.advanced(by: stap), klok.now)
            try? await klok.sleep(until: volgende, tolerance: nil)
        }
        // Eén keer opnieuw, want anders blijft de trainer op het laatste doel staan.
        for _ in 0..<2 where await !heeft(rit.rustdoel) { await stuur(rit.rustdoel) }
        if await !heeft(rit.rustdoel) { await trainer.stelDoelInZodraVerbonden(rit.rustdoel) }
    }

    private func heeft(_ doel: Doelvermogen) async -> Bool {
        // Het nummer verandert pas bij de volgende verbinding.
        guard await trainer.isVerbonden else { return false }
        let sessie = await trainer.sessie
        return gestuurd.map { $0 == (doel, sessie) } ?? false
    }

    private func stuur(_ doel: Doelvermogen) async {
        // Eerst het nummer: komt er tijdens het sturen een nieuwe sessie, dan
        // gaat het doel daarna nog een keer.
        let sessie = await trainer.sessie
        do {
            try await trainer.stelDoelIn(doel)
            gestuurd = (doel, sessie)
            mislukt = nil
        } catch {
            gestuurd = nil
            mislukt = (error, sessie, klok.now.advanced(by: Self.naMislukken))
        }
    }

    /// Leest de trainer uit en laat de rit weten of er wordt getrapt.
    private func meet() async -> (Meting?, Trainerfout?) {
        do {
            let meting = try await trainer.meet()
            rit.verwerk(meting, op: klok.now)
            return (meting, nil)
        } catch {
            rit.trainerIsWeg(op: klok.now)
            return (nil, error)
        }
    }

    private func werkBij() async -> Ritbeeld {
        let doel = rit.doel(op: klok.now)
        if await !heeft(doel) {
            let sessie = await trainer.sessie
            // Een nieuwe verbinding krijgt het doel meteen.
            if mislukt.map({ $0.sessie != sessie || klok.now >= $0.opnieuwVanaf }) ?? true {
                await stuur(doel)
            }
        }
        let (meting, meetfout) = await meet()
        // Sturen kan seconden duren. Het beeld gaat over nu.
        let nu = klok.now
        let stand = rit.stand(op: nu)
        return Ritbeeld(
            waardes: EilandWaardes(
                doel: rit.doel(op: nu).watt, gemeten: meting?.vermogen, cadans: meting?.cadans,
                hartslag: hartslag(), resterend: stand.resterendInBlok, verschil: rit.verschil,
                volgendDoel: stand.volgendDoel?.watt),
            pauze: rit.pauze, stand: stand, trainerfout: meetfout ?? mislukt?.fout)
    }
}
