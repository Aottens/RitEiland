/// Alles wat de vensters tijdens een rit laten zien.
public struct Ritbeeld: Equatable, Sendable {
    public let waardes: EilandWaardes
    public let isPauze: Bool
    public let stand: Ritstand
}

/// Speelt een training af op een trainer: stuurt het doel en leest de metingen.
public actor Ritspeler<Tijd: Clock> where Tijd.Duration == Duration {
    private var rit: Rit<Tijd.Instant>
    private let trainer: any Trainer
    private let klok: Tijd
    /// Het laatst gestuurde doel. Leeg als de trainer het opnieuw moet krijgen.
    private var gestuurd: Doelvermogen?

    public init(rit: Rit<Tijd.Instant>, trainer: any Trainer, klok: Tijd) {
        self.rit = rit
        self.trainer = trainer
        self.klok = klok
    }

    public func zwaarder() { rit.zwaarder() }
    public func lichter() { rit.lichter() }

    public func pauzeOfVerder() {
        if rit.looptNu { rit.pauzeer(op: klok.now) } else { rit.start(op: klok.now) }
    }

    /// Rijdt de training tot het eind, of tot de taak wordt geannuleerd.
    /// De trainer staat daarna in beide gevallen op het rustdoel.
    ///
    /// - Parameter stap: zo vaak wordt er gestuurd, gemeten en getekend.
    public func speel(
        stap: Duration = .milliseconds(250), bijBeeld: @Sendable (Ritbeeld) async -> Void
    ) async throws {
        try await trainer.verbind()
        rit.start(op: klok.now)
        var volgende = klok.now
        while !Task.isCancelled {
            let beeld = await werkBij()
            await bijBeeld(beeld)
            if beeld.stand.isKlaar { break }
            // Na een lange hapering niet alle gemiste stappen inhalen.
            volgende = max(volgende.advanced(by: stap), klok.now)
            try? await klok.sleep(until: volgende, tolerance: nil)
        }
        if gestuurd != rit.rustdoel { try? await trainer.stelDoelIn(rit.rustdoel) }
    }

    private func werkBij() async -> Ritbeeld {
        let stand = rit.stand(op: klok.now)
        let isPauze = !rit.looptNu
        let verschil = rit.verschil
        let doel = isPauze ? rit.rustdoel : stand.doel
        var meting: Meting?
        do {
            if gestuurd != doel {
                try await trainer.stelDoelIn(doel)
                gestuurd = doel
            }
            meting = try await trainer.meet()
        } catch {
            // Verbinding weg: streepjes tonen, en het doel straks opnieuw sturen.
            gestuurd = nil
        }
        return Ritbeeld(
            waardes: EilandWaardes(
                doel: stand.doel.watt, gemeten: meting?.vermogen, cadans: meting?.cadans,
                hartslag: nil, resterend: stand.resterendInBlok, verschil: verschil,
                volgendDoel: stand.volgendDoel?.watt),
            isPauze: isPauze, stand: stand)
    }
}
