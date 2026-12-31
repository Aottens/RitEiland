import RitEilandKern
import Testing

/// Onthoudt elk doel dat binnenkomt, en kan op afroep wegvallen.
private actor Meeluisteraar: Trainer {
    let trainer: NagebootsteTrainer
    private(set) var doelen: [Int] = []

    init(_ trainer: NagebootsteTrainer) { self.trainer = trainer }

    var isVerbonden: Bool { get async { await trainer.isVerbonden } }
    var sessie: Int { get async { await trainer.sessie } }
    func verbind() async throws(Trainerfout) { try await trainer.verbind() }
    func stelDoelIn(_ doel: Doelvermogen) async throws(Trainerfout) {
        try await trainer.stelDoelIn(doel)
        doelen.append(doel.watt)
    }
    func stelDoelInZodraVerbonden(_ doel: Doelvermogen) async {
        await trainer.stelDoelInZodraVerbonden(doel)
    }
    func meet() async throws(Trainerfout) -> Meting { try await trainer.meet() }
}

/// Meet gewoon, maar neemt geen enkel doel aan.
private actor Weigeraar: Trainer {
    private(set) var gevraagd: [Int] = []
    let isVerbonden = true
    let sessie = 1
    func verbind() {}
    func stelDoelIn(_ doel: Doelvermogen) throws(Trainerfout) {
        gevraagd.append(doel.watt)
        throw .geweigerd
    }
    func stelDoelInZodraVerbonden(_ doel: Doelvermogen) {}
    func meet() -> Meting { Meting(vermogen: 70, cadans: 80) }
}

private actor Beelden {
    private(set) var alle: [Ritbeeld] = []
    func erbij(_ beeld: Ritbeeld) { alle.append(beeld) }
}

@Suite struct RitspelerTests {
    private func opstelling(_ training: Training, factor: Int)
        -> (Ritspeler<VersneldeKlok>, Meeluisteraar, NagebootsteTrainer)
    {
        let klok = VersneldeKlok(factor: factor)
        let trainer = NagebootsteTrainer(tijd: { klok.now.sindsStart })
        let luisteraar = Meeluisteraar(trainer)
        let speler = Ritspeler(rit: Rit(training: training, ftp: 195), trainer: luisteraar, klok: klok)
        return (speler, luisteraar, trainer)
    }

    /// Elke training rijdt helemaal uit, met de stap van de echte app.
    @Test(.timeLimit(.minutes(1)), arguments: EigenTraining.alle)
    func trainingLooptHelemaalDoor(eigen: EigenTraining) async throws {
        let klok = Sprongklok()
        let luisteraar = Meeluisteraar(NagebootsteTrainer(tijd: { klok.sindsBegin }))
        let speler = Ritspeler(
            rit: Rit(training: try eigen.lees(), ftp: 195), trainer: luisteraar, klok: klok)
        let beelden = Beelden()

        try await speler.speel { await beelden.erbij($0) }

        #expect(klok.sindsBegin == .seconds(eigen.minuten * 60))

        // Elk blok kreeg één keer zijn doel, in volgorde, en daarna rust.
        #expect(await luisteraar.doelen == eigen.blokken.map(\.watt) + [50])
        let alle = await beelden.alle
        #expect(alle.last?.stand.isKlaar == true)
        #expect(alle.compactMap(\.stand.blok).max() == eigen.blokken.count - 1)
        // Het vermogen volgt: halverwege elk blok zit de trainer op het doel.
        for (nummer, blok) in eigen.blokken.enumerated() {
            let helft = alle.last {
                $0.stand.blok == nummer && $0.stand.resterendInBlok > .seconds(blok.seconden / 2)
            }
            let gemeten = try #require(helft?.waardes.gemeten)
            #expect(abs(gemeten - blok.watt) <= 1, "blok \(nummer)")
        }
    }

    private let lang = Training(
        naam: "Lang", blokken: [Blok(duur: .seconds(36_000), deelVanFTP: 100.0 / 195)])

    /// Wacht tot het beeld klopt, hoogstens 10 seconden.
    private func wacht(_ beelden: Beelden, tot klopt: (Ritbeeld) -> Bool) async throws -> Ritbeeld {
        for _ in 0..<1000 {
            if let beeld = await beelden.alle.last, klopt(beeld) { return beeld }
            try await Task.sleep(for: .milliseconds(10))
        }
        throw Trainerfout.onbereikbaar
    }

    @Test(.timeLimit(.minutes(1)))
    func schakelenPauzerenEnStoppen() async throws {
        let (speler, luisteraar, _) = opstelling(lang, factor: 100)
        let beelden = Beelden()
        let taak = Task { try await speler.speel(stap: .seconds(1)) { await beelden.erbij($0) } }
        _ = try await wacht(beelden) { $0.waardes.gemeten == 100 }

        await speler.zwaarder()
        let zwaarder = try await wacht(beelden) { $0.waardes.gemeten == 105 }
        #expect(zwaarder.waardes.verschilTekst == "+5 W")

        await speler.pauzeOfVerder()
        let pauze = try await wacht(beelden) { $0.isPauze && $0.waardes.gemeten == 50 }
        try await Task.sleep(for: .milliseconds(50))
        #expect(await beelden.alle.last?.stand.resterendInRit == pauze.stand.resterendInRit)

        await speler.pauzeOfVerder()
        _ = try await wacht(beelden) { !$0.isPauze && $0.waardes.gemeten == 105 }

        taak.cancel()
        try await taak.value
        // Na de pauze gaat het doel geleidelijk terug.
        #expect(await luisteraar.doelen.starts(with: [100, 105, 50]))
        #expect(await luisteraar.doelen.suffix(2) == [105, 50])
    }

    @Test(.timeLimit(.minutes(1)))
    func naWegvallenKrijgtDeTrainerHetDoelOpnieuw() async throws {
        let (speler, luisteraar, trainer) = opstelling(lang, factor: 100)
        let beelden = Beelden()
        let taak = Task { try await speler.speel(stap: .seconds(1)) { await beelden.erbij($0) } }
        _ = try await wacht(beelden) { $0.waardes.gemeten == 100 }

        await trainer.valWeg()
        let weg = try await wacht(beelden) { $0.waardes.gemeten == nil }
        #expect(weg.waardes.gemetenTekst == "–")

        #expect(weg.pauze == .trainerWeg)

        await trainer.komTerug()
        try await trainer.verbind()
        _ = try await wacht(beelden) { $0.waardes.gemeten == 100 }
        taak.cancel()
        try await taak.value
        #expect(await luisteraar.doelen.starts(with: [100, 50]))
        #expect(await luisteraar.doelen.suffix(2) == [100, 50])
    }

    /// Weg en terug tussen twee metingen: geen enkele meting mislukt, en toch
    /// is de trainer zijn doel kwijt.
    @Test func eenOnderbrekingTussenTweeMetingenValtOp() async throws {
        let klok = Sprongklok()
        let trainer = NagebootsteTrainer(tijd: { klok.sindsBegin })
        let luisteraar = Meeluisteraar(trainer)
        let speler = Ritspeler(
            rit: Rit(
                training: Training(
                    naam: "Kort", blokken: [Blok(duur: .seconds(10), deelVanFTP: 100.0 / 195)]),
                ftp: 195),
            trainer: luisteraar, klok: klok)
        let beelden = Beelden()
        try await speler.speel { beeld in
            await beelden.erbij(beeld)
            if await beelden.alle.count == 10 {
                await trainer.valWeg()
                await trainer.komTerug()
                try? await trainer.verbind()
            }
        }
        #expect(await luisteraar.doelen == [100, 100, 50])
        #expect(await !beelden.alle.contains { $0.waardes.gemeten == nil })
    }

    @Test func eenGeweigerdDoelGaatNa2SecondenOpnieuw() async throws {
        let klok = Sprongklok()
        let trainer = Weigeraar()
        let speler = Ritspeler(
            rit: Rit(
                training: Training(
                    naam: "Kort", blokken: [Blok(duur: .seconds(5), deelVanFTP: 0.5)]), ftp: 200),
            trainer: trainer, klok: klok)
        let beelden = Beelden()
        try await speler.speel { await beelden.erbij($0) }
        // Op 0, 2 en 4 seconden, en aan het eind 2 keer het rustdoel.
        #expect(await trainer.gevraagd == [100, 100, 100, 50, 50])
        // De meting gaat gewoon door, en het venster kan zeggen wat er is.
        #expect(await beelden.alle.first?.waardes.gemeten == 70)
        #expect(await beelden.alle.first?.trainerfout == .geweigerd)
    }

    @Test func pauzeVoorHetBeginTelt() async throws {
        let (speler, luisteraar, _) = opstelling(lang, factor: 100)
        await speler.pauzeOfVerder()
        let beelden = Beelden()
        let taak = Task { try await speler.speel(stap: .seconds(1)) { await beelden.erbij($0) } }
        let pauze = try await wacht(beelden) { $0.isPauze && $0.waardes.gemeten == 50 }
        #expect(pauze.stand.resterendInRit == lang.duur)
        await speler.pauzeOfVerder()
        _ = try await wacht(beelden) { !$0.isPauze && $0.waardes.gemeten == 100 }
        taak.cancel()
        try await taak.value
        #expect(await luisteraar.doelen.first == 50)
        #expect(await luisteraar.doelen.suffix(2) == [100, 50])
    }

    @Test func gestoptVoorHetBeginLaatDeTrainerMetRust() async throws {
        let (speler, luisteraar, trainer) = opstelling(lang, factor: 100)
        let taak = Task {
            while !Task.isCancelled { await Task.yield() }
            try await speler.speel { _ in }
        }
        taak.cancel()
        try await taak.value
        #expect(await luisteraar.doelen.isEmpty)
        #expect(await !trainer.isVerbonden)
    }

    @Test func zonderTrainerBegintDeRitNiet() async {
        let (speler, luisteraar, trainer) = opstelling(lang, factor: 100)
        await trainer.valWeg()
        await #expect(throws: Trainerfout.onbereikbaar) { try await speler.speel { _ in } }
        #expect(await luisteraar.doelen.isEmpty)
    }
}
