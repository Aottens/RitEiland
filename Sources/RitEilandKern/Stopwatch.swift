/// Meet verstreken tijd en kan op pauze. Rekent met momenten van een klok
/// en telt dus geen tikken.
public struct Stopwatch<Moment: InstantProtocol>: Sendable where Moment.Duration == Duration {
    private var eerder = Duration.zero
    private var gestartOp: Moment?

    public init() {}

    public var looptNu: Bool { gestartOp != nil }

    public func verstreken(op nu: Moment) -> Duration {
        eerder + (gestartOp?.duration(to: nu) ?? .zero)
    }

    public mutating func start(op nu: Moment) {
        guard gestartOp == nil else { return }
        gestartOp = nu
    }

    public mutating func pauzeer(op nu: Moment) {
        eerder = verstreken(op: nu)
        gestartOp = nil
    }
}
