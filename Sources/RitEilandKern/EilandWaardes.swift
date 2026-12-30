/// Alles wat het eiland laat zien, los van hoe het getekend wordt.
public struct EilandWaardes: Equatable, Sendable {
    public var doel: Int
    public var gemeten: Int?
    public var cadans: Int?
    public var hartslag: Int?
    public var resterend: Duration
    /// Verschil door schakelen, in watt.
    public var verschil: Int
    /// Het doel van het volgende blok. Alleen gevuld vlak voor dat blok.
    public var volgendDoel: Int?

    public init(
        doel: Int, gemeten: Int?, cadans: Int?, hartslag: Int?,
        resterend: Duration, verschil: Int = 0, volgendDoel: Int? = nil
    ) {
        self.doel = doel
        self.gemeten = gemeten
        self.cadans = cadans
        self.hartslag = hartslag
        self.resterend = resterend
        self.verschil = verschil
        self.volgendDoel = volgendDoel
    }

    /// Verzonnen waardes, om het uiterlijk te bekijken.
    public static let voorbeeld = EilandWaardes(
        doel: 130, gemeten: 128, cadans: 88, hartslag: 121,
        resterend: .seconds(245), verschil: 10)

    /// Alleen na het laatste blok is er geen tijd meer over.
    public var isKlaar: Bool { resterend <= .zero }

    public var doelTekst: String { "\(doel) W" }
    public var gemetenTekst: String { gemeten.map { "\($0) W" } ?? Self.onbekend }
    public var cadansTekst: String { cadans.map(String.init) ?? Self.onbekend }
    public var hartslagTekst: String { hartslag.map(String.init) ?? Self.onbekend }

    /// Bijvoorbeeld "+10 W". Leeg als er niet geschakeld is.
    public var verschilTekst: String? {
        guard verschil != 0 else { return nil }
        return verschil > 0 ? "+\(verschil) W" : "-\(verschil.magnitude) W"
    }

    /// Bijvoorbeeld "straks 145 W". Leeg als er nog geen nieuw blok aankomt.
    public var volgendTekst: String? { volgendDoel.map { "straks \($0) W" } }

    /// Minuten en seconden, naar boven afgerond: "0:00" betekent echt klaar.
    public var resterendTekst: String {
        let (heel, rest) = resterend.components
        let seconden = max(0, heel + (rest > 0 ? 1 : 0))
        let s = seconden % 60
        return "\(seconden / 60):\(s < 10 ? "0" : "")\(s)"
    }

    private static let onbekend = "–"
}
