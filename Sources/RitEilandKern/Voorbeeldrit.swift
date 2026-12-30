import Foundation

/// Een verzonnen rit die steeds opnieuw begint, om het eiland te bekijken.
/// Er komt geen trainer aan te pas.
public struct Voorbeeldrit: Sendable {
    /// Zo lang van tevoren toont het eiland het volgende doel.
    public static let aankondiging = Duration.seconds(10)
    public static let stap = 5

    static let blokken: [(duur: Int, watt: Int)] = [(40, 80), (40, 120), (30, 135), (40, 100)]

    /// Verschil door schakelen, in watt.
    public private(set) var verschil = 0

    public init() {}

    public mutating func zwaarder() { schakel(Self.stap) }
    public mutating func lichter() { schakel(-Self.stap) }

    /// Verder schakelen dan het hoogste of laagste doel heeft geen zin.
    private mutating func schakel(_ stap: Int) {
        let nieuw = verschil + stap
        let heeftZin = Self.blokken.contains { Doelvermogen($0.watt + nieuw).watt == $0.watt + nieuw }
        if heeftZin { verschil = nieuw }
    }

    /// - Parameter trapt: tijdens een pauze vallen vermogen en cadans weg.
    public func waardes(na verstreken: Duration, trapt: Bool = true) -> EilandWaardes {
        let totaal = Self.blokken.reduce(0) { $0 + $1.duur }
        let seconden = max(0, verstreken / .seconds(1))
        var plek = seconden.truncatingRemainder(dividingBy: Double(totaal))
        var nummer = 0
        while plek >= Double(Self.blokken[nummer].duur) {
            plek -= Double(Self.blokken[nummer].duur)
            nummer += 1
        }
        let resterend = Duration.seconds(Double(Self.blokken[nummer].duur) - plek)
        let volgende = Self.blokken[(nummer + 1) % Self.blokken.count]
        let doel = Doelvermogen(Self.blokken[nummer].watt + verschil).watt
        // Kleine golven, zodat de getallen bewegen zoals tijdens een rit.
        let golf = sin(seconden / 3)
        return EilandWaardes(
            doel: doel,
            gemeten: trapt ? doel + Int((3 * golf).rounded()) : 0,
            cadans: trapt ? 88 + Int((2 * golf).rounded()) : 0,
            hartslag: 121 + Int((4 * sin(seconden / 20)).rounded()),
            resterend: resterend,
            verschil: verschil,
            volgendDoel: resterend <= Self.aankondiging
                ? Doelvermogen(volgende.watt + verschil).watt : nil)
    }
}
