/// Eén blok van een training met een vast vermogen.
public struct Blok: Equatable, Sendable {
    public let duur: Duration
    /// Het vermogen als deel van de FTP. 0,5 is de helft.
    public let deelVanFTP: Double
    /// Gewenste cadans, als die in de training staat.
    public let cadans: Int?

    public init(duur: Duration, deelVanFTP: Double, cadans: Int? = nil) {
        self.duur = duur
        self.deelVanFTP = deelVanFTP
        self.cadans = cadans
    }

    /// Afgerond op hele watts, want in de bestanden is het deel ook afgerond.
    public func watt(ftp: Int) -> Int {
        Int((deelVanFTP * Double(ftp)).rounded())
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
        let watts = blokken.map { $0.watt(ftp: ftp) }
        guard let laagste = watts.min(), let hoogste = watts.max() else { return "Geen blokken" }
        let vermogen = laagste == hoogste ? "\(laagste) W" : "\(laagste) tot \(hoogste) W"
        return "\(minuten) min · \(vermogen)"
    }
}
