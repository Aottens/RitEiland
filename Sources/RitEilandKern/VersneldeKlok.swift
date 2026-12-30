/// Een klok die een vast aantal keer sneller loopt dan de echte tijd.
///
/// De tijd komt uit de systeemklok en wordt vermenigvuldigd. Er wordt niet
/// geteld, dus de klok loopt niet achter als de computer het druk heeft.
/// Voor de echte tijd is er `ContinuousClock`; beide zijn een `Clock`.
public struct VersneldeKlok: Clock {
    public struct Instant: InstantProtocol {
        /// Versnelde tijd sinds de klok is gemaakt.
        public let sindsStart: Duration

        public func advanced(by duration: Duration) -> Instant {
            Instant(sindsStart: sindsStart + duration)
        }

        public func duration(to other: Instant) -> Duration {
            other.sindsStart - sindsStart
        }

        public static func < (links: Instant, rechts: Instant) -> Bool {
            links.sindsStart < rechts.sindsStart
        }
    }

    public let factor: Int
    private let echt = ContinuousClock()
    private let begin: ContinuousClock.Instant

    public init(factor: Int) {
        precondition(factor >= 1, "factor moet 1 of hoger zijn")
        self.factor = factor
        self.begin = echt.now
    }

    public var now: Instant {
        Instant(sindsStart: begin.duration(to: echt.now) * factor)
    }

    public var minimumResolution: Duration { echt.minimumResolution * factor }

    public func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        try await echt.sleep(
            until: begin.advanced(by: deadline.sindsStart / factor),
            tolerance: tolerance.map { $0 / factor })
    }
}
