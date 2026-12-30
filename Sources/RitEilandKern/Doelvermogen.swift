/// Het laagste en hoogste doel dat de app naar een trainer stuurt.
///
/// Instelbaar, maar nooit ruimer dan 40 tot 250 W. Een waarde daarbuiten
/// wordt teruggebracht naar 40 of 250.
public struct Vermogensgrenzen: Equatable, Sendable {
    public let laagste: Int
    public let hoogste: Int

    public init(laagste: Int, hoogste: Int) {
        precondition(laagste <= hoogste, "laagste moet kleiner zijn dan of gelijk aan hoogste")
        self.laagste = min(max(laagste, 40), 250)
        self.hoogste = min(max(hoogste, 40), 250)
    }

    public static let standaard = Vermogensgrenzen(laagste: 40, hoogste: 250)
}

/// Een doel in watt dat altijd binnen de grenzen ligt, dus ook altijd
/// tussen 40 en 250 W.
public struct Doelvermogen: Equatable, Sendable {
    public let watt: Int

    public init(_ watt: Int, grenzen: Vermogensgrenzen = .standaard) {
        self.watt = min(max(watt, grenzen.laagste), grenzen.hoogste)
    }
}
