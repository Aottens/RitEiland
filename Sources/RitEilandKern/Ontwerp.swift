import Foundation

public enum Ontwerpfout: Error, Equatable, LocalizedError {
    case geenLeesbaarBestand
    case nieuwereVersie
    case geenNaam
    case geenBlokken
    /// Een getal buiten het bereik. Het venster laat dit niet toe.
    case ongeldigOnderdeel(nummer: Int)
    case teLang

    public var errorDescription: String? {
        switch self {
        case .geenLeesbaarBestand: "Dit is geen leesbare training."
        case .nieuwereVersie: "Deze training is gemaakt met een nieuwere versie van de app."
        case .geenNaam: "Geef de training een naam."
        case .geenBlokken: "Voeg een blok toe."
        case .ongeldigOnderdeel(let nummer): "Onderdeel \(nummer) klopt niet."
        case .teLang: "De training is langer dan 24 uur."
        }
    }
}

/// Eén blok zoals je het invult.
public struct Bouwblok: Codable, Equatable, Identifiable, Sendable {
    public enum Eenheid: String, Codable, CaseIterable, Sendable {
        case procent, watt

        /// Ruim, want de grens voor de trainer komt uit de instellingen.
        public var bereik: ClosedRange<Int> {
            switch self {
            case .procent: 10...400
            case .watt: Vermogensgrenzen.uiterste
            }
        }

        public func binnen(_ waarde: Int) -> Int {
            min(max(waarde, bereik.lowerBound), bereik.upperBound)
        }

        func vermogen(_ waarde: Int) -> Vermogen {
            switch self {
            case .procent: .deelVanFTP(Double(waarde) / 100)
            case .watt: .watt(waarde)
            }
        }
    }

    /// 5 seconden tot 4 uur.
    public static let duurBereik = 5...14_400

    /// Alleen om blokken in het venster uit elkaar te houden. Staat niet in het bestand.
    public private(set) var id = UUID()
    public var seconden: Int
    /// In procent van de FTP of in watt.
    public var vermogen: Int
    /// Alleen bij een opbouw of afbouw.
    public var eindvermogen: Int?
    public private(set) var eenheid: Eenheid

    private enum CodingKeys: CodingKey { case seconden, vermogen, eindvermogen, eenheid }

    public init(seconden: Int, vermogen: Int, eindvermogen: Int? = nil, eenheid: Eenheid) {
        self.seconden = seconden
        self.vermogen = vermogen
        self.eindvermogen = eindvermogen
        self.eenheid = eenheid
    }

    public var blok: Blok {
        Blok(
            duur: .seconds(seconden), vermogen: eenheid.vermogen(vermogen),
            eindvermogen: eindvermogen.map(eenheid.vermogen))
    }

    /// Zet het vermogen om, zodat het blok ongeveer even zwaar blijft.
    /// Past dat niet in het bereik, dan wordt het de dichtstbijzijnde waarde.
    public mutating func wissel(naar nieuw: Eenheid, ftp: Int) {
        guard nieuw != eenheid else { return }
        let zetOm = { (watt: Int) in
            nieuw.binnen(
                nieuw == .watt ? watt : Int((Double(watt) * 100 / Double(ftp)).rounded()))
        }
        let oud = blok
        vermogen = zetOm(oud.watt(ftp: ftp))
        if eindvermogen != nil { eindvermogen = zetOm(oud.eindwatt(ftp: ftp)) }
        eenheid = nieuw
    }

    /// Als de trainer iets anders krijgt dan er in het blok staat.
    public func waarschuwing(ftp: Int, grenzen: Vermogensgrenzen) -> String? {
        let watts = [blok.watt(ftp: ftp), blok.eindwatt(ftp: ftp)]
        var zinnen: [String] = []
        if let hoogste = watts.max(), hoogste > grenzen.hoogste {
            zinnen.append(
                "\(hoogste) W is meer dan je maximum. De trainer krijgt \(grenzen.hoogste) W.")
        }
        if let laagste = watts.min(), laagste < grenzen.laagste {
            zinnen.append("\(laagste) W is te laag. De trainer krijgt \(grenzen.laagste) W.")
        }
        return zinnen.isEmpty ? nil : zinnen.joined(separator: " ")
    }

    var isGeldig: Bool {
        Self.duurBereik.contains(seconden) && eenheid.bereik.contains(vermogen)
            && eindvermogen.map(eenheid.bereik.contains) ?? true
    }

    /// Hetzelfde blok, als nieuw blok ernaast.
    public var kopie: Bouwblok {
        var kopie = self
        kopie.id = UUID()
        return kopie
    }
}

/// Eén los blok, of een rij blokken die een aantal keer terugkomt.
public struct Onderdeel: Codable, Equatable, Identifiable, Sendable {
    public static let keerBereik = 2...99

    public private(set) var id = UUID()
    /// 1 bij een los blok.
    public var keer: Int
    public var blokken: [Bouwblok]

    private enum CodingKeys: CodingKey { case keer, blokken }

    private init(keer: Int, blokken: [Bouwblok]) {
        self.keer = keer
        self.blokken = blokken
    }

    public static func los(_ blok: Bouwblok) -> Onderdeel { Onderdeel(keer: 1, blokken: [blok]) }
    public static func herhaling(_ keer: Int, _ blokken: [Bouwblok]) -> Onderdeel {
        Onderdeel(keer: keer, blokken: blokken)
    }

    public var isHerhaling: Bool { keer != 1 }

    var isGeldig: Bool {
        (isHerhaling ? Self.keerBereik.contains(keer) && !blokken.isEmpty : blokken.count == 1)
            && blokken.allSatisfy(\.isGeldig)
    }

    public var kopie: Onderdeel {
        Onderdeel(keer: keer, blokken: blokken.map(\.kopie))
    }
}

/// Een zelfgemaakte training, zoals je hem bewerkt en bewaart.
///
/// Het bestand is JSON. In .zwo passen geen vaste watts.
public struct Ontwerp: Equatable, Sendable {
    public var naam: String
    public var onderdelen: [Onderdeel]

    public init(naam: String, onderdelen: [Onderdeel]) {
        self.naam = naam
        self.onderdelen = onderdelen
    }

    /// De training om te rijden: elke herhaling is uitgeschreven.
    public var training: Training {
        Training(
            naam: naam,
            blokken: onderdelen.flatMap { onderdeel in
                Array(repeating: onderdeel.blokken.map(\.blok), count: max(0, onderdeel.keer))
                    .flatMap { $0 }
            })
    }

    /// Waarom deze training niet te bewaren is. Leeg als alles klopt.
    public var fout: Ontwerpfout? {
        if naam.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .geenNaam }
        if onderdelen.isEmpty { return .geenBlokken }
        if let plek = onderdelen.firstIndex(where: { !$0.isGeldig }) {
            return .ongeldigOnderdeel(nummer: plek + 1)
        }
        // Elk getal heeft nu een grens. Een som per onderdeel loopt dus niet over.
        var seconden = 0
        for onderdeel in onderdelen {
            seconden += onderdeel.keer * onderdeel.blokken.reduce(0) { $0 + $1.seconden }
            if seconden > 86_400 { return .teLang }
        }
        return nil
    }

    // MARK: Bestand

    private static let versie = 1

    private struct Kop: Codable { let versie: Int }
    private struct Bestand: Codable {
        let versie: Int
        let naam: String
        let onderdelen: [Onderdeel]
    }

    public static func lees(_ data: Data) throws(Ontwerpfout) -> Ontwerp {
        let decoder = JSONDecoder()
        guard let kop = try? decoder.decode(Kop.self, from: data) else {
            throw .geenLeesbaarBestand
        }
        guard kop.versie <= versie else { throw .nieuwereVersie }
        guard let bestand = try? decoder.decode(Bestand.self, from: data) else {
            throw .geenLeesbaarBestand
        }
        let ontwerp = Ontwerp(naam: bestand.naam, onderdelen: bestand.onderdelen)
        if let fout = ontwerp.fout { throw fout }
        return ontwerp
    }

    public func bestandsinhoud() throws -> Data {
        if let fout { throw fout }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(
            Bestand(
                versie: Self.versie, naam: naam.trimmingCharacters(in: .whitespacesAndNewlines),
                onderdelen: onderdelen))
    }
}

extension Array where Element: Identifiable {
    /// Eén plek omhoog (-1) of omlaag (1). Doet niets aan de rand.
    public mutating func verplaats(_ id: Element.ID, met stap: Int) {
        guard let van = firstIndex(where: { $0.id == id }), indices.contains(van + stap)
        else { return }
        swapAt(van, van + stap)
    }

    public mutating func voegToe(_ nieuw: Element, na id: Element.ID) {
        guard let plek = firstIndex(where: { $0.id == id }) else { return }
        insert(nieuw, at: plek + 1)
    }
}

/// Een duur als minuten en seconden, zoals 5:30.
public enum Duurtekst {
    public static func schrijf(_ seconden: Int) -> String {
        let rest = seconden % 60
        return "\(seconden / 60):\(rest < 10 ? "0" : "")\(rest)"
    }

    /// Een los getal is in minuten. Geeft leeg als het geen duur is.
    public static func lees(_ tekst: String) -> Int? {
        let delen = tekst.trimmingCharacters(in: .whitespaces)
            .split(separator: ":", omittingEmptySubsequences: false)
        guard (1...2).contains(delen.count),
            delen.allSatisfy({ $0.allSatisfy { ("0"..."9").contains($0) } }),
            let minuten = Int(delen[0]), minuten <= 100_000
        else { return nil }
        // Tijdens het typen: "5:" is nog 5 minuten.
        guard delen.count == 2, !delen[1].isEmpty else { return minuten * 60 }
        guard let seconden = Int(delen[1]), seconden < 60 else { return nil }
        return minuten * 60 + seconden
    }
}
