import Sneltoetsen

/// Legt niets vast bij macOS, zodat een test nooit een toets van iemand afpakt.
@MainActor
final class Proeftoetsenbord: Toetsenbord {
    private let bezet: Set<Sneltoets>
    private var acties: [Sneltoets: @MainActor () -> Void] = [:]

    init(bezet: Set<Sneltoets> = []) { self.bezet = bezet }

    var vastgelegd: Set<Sneltoets> { Set(acties.keys) }

    func legVast(_ acties: [Sneltoets: @MainActor () -> Void]) -> Set<Sneltoets> {
        self.acties = acties.filter { !bezet.contains($0.key) }
        return bezet.intersection(acties.keys)
    }

    func geefVrij() { acties = [:] }

    func druk(_ toets: Sneltoets) { acties[toets]?() }
}
