import RitEilandKern
import Testing

@Suite struct StopwatchTests {
    private let begin = ContinuousClock().now
    private func na(_ seconden: Int) -> ContinuousClock.Instant {
        begin.advanced(by: .seconds(seconden))
    }

    @Test func pauzeTeltNietMee() {
        var stopwatch = Stopwatch<ContinuousClock.Instant>()
        #expect(stopwatch.verstreken(op: na(5)) == .zero)

        stopwatch.start(op: na(10))
        #expect(stopwatch.verstreken(op: na(25)) == .seconds(15))

        stopwatch.pauzeer(op: na(30))
        #expect(!stopwatch.looptNu)
        #expect(stopwatch.verstreken(op: na(100)) == .seconds(20))

        stopwatch.start(op: na(100))
        #expect(stopwatch.looptNu)
        #expect(stopwatch.verstreken(op: na(101)) == .seconds(21))
    }

    @Test func tweeKeerStartenOfPauzerenVerandertNiets() {
        var stopwatch = Stopwatch<ContinuousClock.Instant>()
        stopwatch.start(op: na(0))
        stopwatch.start(op: na(10))
        #expect(stopwatch.verstreken(op: na(20)) == .seconds(20))
        stopwatch.pauzeer(op: na(20))
        stopwatch.pauzeer(op: na(30))
        #expect(stopwatch.verstreken(op: na(40)) == .seconds(20))
    }
}
