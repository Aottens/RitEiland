import EilandBeeld
import EilandVenster
import Foundation
import Observation
import RitEilandKern

/// Speelt de verzonnen rit af in het eiland. Stap 2 vervangt dit door een
/// echte training.
@MainActor
@Observable
final class Voorbeeldspeler {
    private(set) var isBezig = false

    @ObservationIgnored private let klok = ContinuousClock()
    @ObservationIgnored private let stand = Eilandstand(waardes: Voorbeeldrit().waardes(na: .zero))
    @ObservationIgnored private var rit = Voorbeeldrit()
    @ObservationIgnored private var stopwatch = Stopwatch<ContinuousClock.Instant>()
    @ObservationIgnored private var lus: Task<Void, Never>?
    @ObservationIgnored private var activiteit: (any NSObjectProtocol)?
    @ObservationIgnored private lazy var venster = EilandVenster(
        stand: stand,
        acties: EilandActies(
            lichter: { [unowned self] in rit.lichter(); werkBij() },
            zwaarder: { [unowned self] in rit.zwaarder(); werkBij() },
            pauzeOfVerder: { [unowned self] in pauzeOfVerder() },
            stop: { [unowned self] in stop() }))

    func start() {
        guard !isBezig else { return }
        isBezig = true
        rit = Voorbeeldrit()
        stopwatch = Stopwatch()
        stopwatch.start(op: klok.now)
        werkBij()
        venster.toon()
        // Anders remt macOS de app af zodra een video schermvullend speelt.
        activiteit = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "Het eiland is zichtbaar")
        lus = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                self?.werkBij()
            }
        }
    }

    func stop() {
        guard isBezig else { return }
        isBezig = false
        lus?.cancel()
        venster.verberg()
        if let activiteit { ProcessInfo.processInfo.endActivity(activiteit) }
        activiteit = nil
    }

    private func pauzeOfVerder() {
        if stopwatch.looptNu {
            stopwatch.pauzeer(op: klok.now)
        } else {
            stopwatch.start(op: klok.now)
        }
        werkBij()
    }

    private func werkBij() {
        guard isBezig else { return }
        let trapt = stopwatch.looptNu
        stand.isPauze = !trapt
        stand.waardes = rit.waardes(na: stopwatch.verstreken(op: klok.now), trapt: trapt)
    }
}
