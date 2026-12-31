import Foundation

/// Haalt dubbele drukken weg als er meer shifters tegelijk verbonden zijn.
///
/// Horen twee controllers bij elkaar, dan kan de ene ook de knoppen van de andere
/// doorgeven. Eén druk komt dan twee keer binnen, kort na elkaar.
public struct Drukfilter: Sendable {
    /// Bij anderen zat er 10 tot 90 ms tussen. Zo snel drukt niemand op twee
    /// apparaten na elkaar dezelfde kant op.
    static let venster = Duration.milliseconds(250)

    /// Per richting apart: beide knoppen samen komen door elkaar binnen.
    private var laatste: [Schakelstap: (van: UUID, op: Duration)] = [:]

    public init() {}

    /// - Parameter op: de verstreken tijd van een klok.
    public mutating func telt(_ stap: Schakelstap, van shifter: UUID, op nu: Duration) -> Bool {
        if let vorige = laatste[stap], vorige.van != shifter, nu - vorige.op < Self.venster {
            return false
        }
        laatste[stap] = (shifter, nu)
        return true
    }
}
