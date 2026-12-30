import RitEilandKern
import Testing

@Suite struct NagebootsteTrainerTests {
    private func verbondenTrainer(doel: Int) async throws -> NagebootsteTrainer {
        let trainer = NagebootsteTrainer()
        try await trainer.verbind()
        try await trainer.stelDoelIn(Doelvermogen(doel))
        return trainer
    }

    @Test func vermogenLooptGeleidelijkNaarHetDoel() async throws {
        let trainer = try await verbondenTrainer(doel: 100)
        #expect(try await trainer.meet().vermogen == 0)
        await trainer.verstrijk(.seconds(2))
        #expect(try await trainer.meet() == Meting(vermogen: 63, cadans: 88))
        await trainer.verstrijk(.seconds(28))
        #expect(try await trainer.meet().vermogen == 100)
    }

    @Test func stapgrootteMaaktNietUit() async throws {
        let grof = try await verbondenTrainer(doel: 140)
        let fijn = try await verbondenTrainer(doel: 140)
        await grof.verstrijk(.seconds(3))
        for _ in 0..<30 { await fijn.verstrijk(.milliseconds(100)) }
        #expect(try await grof.meet() == fijn.meet())
    }

    @Test func stoppenEnWeerTrappen() async throws {
        let trainer = try await verbondenTrainer(doel: 100)
        await trainer.verstrijk(.seconds(30))

        await trainer.stopMetTrappen()
        await trainer.verstrijk(.seconds(5))
        #expect(try await trainer.meet() == Meting(vermogen: 0, cadans: 0))

        await trainer.gaTrappen()
        await trainer.verstrijk(.seconds(30))
        #expect(try await trainer.meet() == Meting(vermogen: 100, cadans: 88))
    }

    @Test func verbindingValtWegEnKomtTerug() async throws {
        let trainer = try await verbondenTrainer(doel: 100)
        await trainer.valWeg()

        #expect(await trainer.isVerbonden == false)
        await #expect(throws: Trainerfout.nietVerbonden) { try await trainer.meet() }
        await #expect(throws: Trainerfout.nietVerbonden) {
            try await trainer.stelDoelIn(Doelvermogen(100))
        }
        await #expect(throws: Trainerfout.onbereikbaar) { try await trainer.verbind() }

        await trainer.komTerug()
        #expect(await trainer.isVerbonden == false)
        try await trainer.verbind()
        #expect(await trainer.isVerbonden)
        // Het oude doel is weg, dus de app moet het opnieuw sturen.
        #expect(await trainer.doel == nil)
    }

    @Test func zonderVerbindingGeenMeting() async {
        let trainer = NagebootsteTrainer()
        await #expect(throws: Trainerfout.nietVerbonden) { try await trainer.meet() }
    }

    /// 60 minuten fietsen in ongeveer 3 seconden echte tijd.
    @Test(.timeLimit(.minutes(1)))
    func eenUurOpDeVersneldeKlok() async throws {
        let klok = VersneldeKlok(factor: 1200)
        let trainer = try await verbondenTrainer(doel: 120)
        let begin = klok.now
        var metingen: [Meting] = []

        for seconde in 1...3600 {
            // Steeds naar een vast moment slapen: te laat wakker worden telt niet op.
            try await klok.sleep(until: begin.advanced(by: .seconds(seconde)), tolerance: nil)
            if seconde == 1801 { try await trainer.stelDoelIn(Doelvermogen(135)) }
            await trainer.verstrijk(.seconds(1))
            metingen.append(try await trainer.meet())
        }

        #expect(begin.duration(to: klok.now) >= .seconds(3600))
        #expect(metingen.count == 3600)
        #expect(metingen[1799] == Meting(vermogen: 120, cadans: 88))
        #expect(metingen[3599] == Meting(vermogen: 135, cadans: 88))
    }
}
