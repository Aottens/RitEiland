import Synchronization

/// Een klok die bij elke wachttijd meteen naar het eind springt.
///
/// Hij hangt niet af van de snelheid van de computer: een rit van 80 minuten
/// geeft altijd precies dezelfde stappen. Voor één wachtende tegelijk.
final class Sprongklok: Clock {
    typealias Instant = ContinuousClock.Instant

    let begin = ContinuousClock().now
    private let verstreken = Mutex(Duration.zero)

    var sindsBegin: Duration { verstreken.withLock { $0 } }
    var now: Instant { begin.advanced(by: sindsBegin) }
    var minimumResolution: Duration { .nanoseconds(1) }

    func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        try Task.checkCancellation()
        let doel = begin.duration(to: deadline)
        verstreken.withLock { $0 = max($0, doel) }
    }
}
