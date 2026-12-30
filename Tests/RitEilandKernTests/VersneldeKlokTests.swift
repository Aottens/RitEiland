import RitEilandKern
import Testing

@Suite struct VersneldeKlokTests {
    @Test func eenMinuutDuurtEenFractieVanEenSeconde() async throws {
        let klok = VersneldeKlok(factor: 600)
        let echt = ContinuousClock()
        let echtBegin = echt.now
        let begin = klok.now

        try await klok.sleep(for: .seconds(60))

        // Slapen mag langer duren dan gevraagd, maar nooit korter.
        #expect(begin.duration(to: klok.now) >= .seconds(60))
        let echteDuur = echtBegin.duration(to: echt.now)
        #expect(echteDuur >= .milliseconds(99))
        #expect(echteDuur < .seconds(20))
    }

    @Test func factorEenLooptGelijkMetDeEchteTijd() async throws {
        let klok = VersneldeKlok(factor: 1)
        let echt = ContinuousClock()
        let echtVoor = echt.now
        let begin = klok.now
        try await echt.sleep(for: .milliseconds(50))
        let verstreken = begin.duration(to: klok.now)
        let echtVerstreken = echtVoor.duration(to: echt.now)
        #expect(verstreken >= .milliseconds(50))
        #expect(verstreken <= echtVerstreken)
    }

    @Test func eenMomentInHetVerledenWachtNiet() async throws {
        let klok = VersneldeKlok(factor: 1)
        let duur = try await ContinuousClock().measure {
            try await klok.sleep(until: klok.now.advanced(by: .seconds(-3600)), tolerance: nil)
        }
        #expect(duur < .seconds(20))
    }

    @Test func slapenIsTeAnnuleren() async {
        let klok = VersneldeKlok(factor: 1)
        let taak = Task { try await klok.sleep(for: .seconds(3600)) }
        taak.cancel()
        await #expect(throws: CancellationError.self) { try await taak.value }
    }
}
