/// Het laagste en hoogste doel dat de app naar een trainer stuurt.
///
/// Instelbaar binnen `uiterste`. Een waarde daarbuiten wordt teruggebracht
/// naar de dichtstbijzijnde waarde die wel mag.
public struct Vermogensgrenzen: Equatable, Sendable {
    /// Ruimer kan nooit, wat er ook is ingesteld. Dit beschermt tegen een
    /// typefout: in erg-modus houdt de trainer het doel vast.
    public static let uiterste = 40...1000

    public static let standaard = Vermogensgrenzen(laagste: 40, hoogste: 600)

    public let laagste: Int
    public let hoogste: Int

    public init(laagste: Int, hoogste: Int) {
        precondition(laagste <= hoogste, "laagste moet kleiner zijn dan of gelijk aan hoogste")
        self.laagste = Self.binnenUiterste(laagste)
        self.hoogste = Self.binnenUiterste(hoogste)
    }

    private static func binnenUiterste(_ watt: Int) -> Int {
        min(max(watt, uiterste.lowerBound), uiterste.upperBound)
    }
}

/// Een doel in watt dat altijd binnen de grenzen ligt, dus ook altijd
/// binnen `Vermogensgrenzen.uiterste`.
public struct Doelvermogen: Equatable, Sendable {
    public let watt: Int

    public init(_ watt: Int, grenzen: Vermogensgrenzen = .standaard) {
        self.watt = min(max(watt, grenzen.laagste), grenzen.hoogste)
    }
}
