/// Hoe zwaar een blok is: afhankelijk van de FTP, of altijd hetzelfde.
public enum Vermogen: Equatable, Sendable {
    /// 0,5 is de helft van de FTP.
    case deelVanFTP(Double)
    case watt(Int)

    func exact(ftp: Int) -> Double {
        switch self {
        case .deelVanFTP(let deel): deel * Double(ftp)
        case .watt(let watt): Double(watt)
        }
    }

    /// Afgerond op hele watts, want in de bestanden is het deel ook afgerond.
    public func watt(ftp: Int) -> Int { Int(exact(ftp: ftp).rounded()) }
}

/// Eén blok van een training.
public struct Blok: Equatable, Sendable {
    public let duur: Duration
    /// Het vermogen aan het begin van het blok.
    public let vermogen: Vermogen
    /// Bij een opbouw of afbouw: het vermogen aan het eind. Anders leeg.
    public let eindvermogen: Vermogen?
    /// Gewenste cadans, als die in de training staat.
    public let cadans: Int?

    public init(
        duur: Duration, vermogen: Vermogen, eindvermogen: Vermogen? = nil, cadans: Int? = nil
    ) {
        self.duur = duur
        self.vermogen = vermogen
        self.eindvermogen = eindvermogen
        self.cadans = cadans
    }

    public init(duur: Duration, deelVanFTP: Double, cadans: Int? = nil) {
        self.init(duur: duur, vermogen: .deelVanFTP(deelVanFTP), cadans: cadans)
    }

    /// Het vermogen aan het begin.
    public func watt(ftp: Int) -> Int { vermogen.watt(ftp: ftp) }

    /// Het vermogen aan het eind. Zonder opbouw of afbouw gelijk aan het begin.
    public func eindwatt(ftp: Int) -> Int { (eindvermogen ?? vermogen).watt(ftp: ftp) }

    /// Het vermogen na een deel van het blok. Een opbouw verandert gelijkmatig.
    public func watt(ftp: Int, na verstreken: Duration) -> Int {
        guard let eindvermogen else { return watt(ftp: ftp) }
        let begin = vermogen.exact(ftp: ftp)
        let deel = min(max(verstreken / duur, 0), 1)
        return Int((begin + (eindvermogen.exact(ftp: ftp) - begin) * deel).rounded())
    }
}

public struct Training: Equatable, Sendable {
    public internal(set) var naam: String
    public let beschrijving: String
    public let blokken: [Blok]

    public init(naam: String, beschrijving: String = "", blokken: [Blok]) {
        self.naam = naam
        self.beschrijving = beschrijving
        self.blokken = blokken
    }

    public var duur: Duration { blokken.reduce(.zero) { $0 + $1.duur } }

    /// Bijvoorbeeld "30 min · 80 tot 125 W".
    public func samenvatting(ftp: Int) -> String {
        let minuten = Int((duur / .seconds(60)).rounded())
        let watts = blokken.flatMap { [$0.watt(ftp: ftp), $0.eindwatt(ftp: ftp)] }
        guard let laagste = watts.min(), let hoogste = watts.max() else { return "Geen blokken" }
        let vermogen = laagste == hoogste ? "\(laagste) W" : "\(laagste) tot \(hoogste) W"
        return "\(minuten) min · \(vermogen)"
    }
}
