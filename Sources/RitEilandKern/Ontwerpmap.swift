import Foundation

/// De map met zelfgemaakte trainingen. Elke training is één bestand.
public struct Ontwerpmap {
    public struct Bewaard: Equatable, Identifiable, Sendable {
        /// De naam van het bestand. Die blijft gelijk als de training een andere naam krijgt.
        public let bestand: String
        public let ontwerp: Ontwerp
        public var id: String { bestand }
    }

    public struct Inhoud: Equatable, Sendable {
        /// Op naam, met getallen op waarde.
        public let bewaard: [Bewaard]
        /// Bestanden die niet te lezen waren. De app laat deze ook zien.
        public let mislukt: [Trainingenmap.Mislukt]
    }

    private static let soort = "riteiland"

    public let plek: URL
    private let gooiWeg: (URL) throws -> Void

    /// - Parameter gooiWeg: standaard gaat een bestand naar de prullenmand.
    public init(
        _ plek: URL,
        gooiWeg: @escaping (URL) throws -> Void = {
            try FileManager.default.trashItem(at: $0, resultingItemURL: nil)
        }
    ) {
        self.plek = plek
        self.gooiWeg = gooiWeg
    }

    public func lees() -> Inhoud {
        let bestanden: [URL]
        do {
            bestanden = try FileManager.default.contentsOfDirectory(
                at: plek, includingPropertiesForKeys: nil)
        } catch CocoaError.fileReadNoSuchFile {
            // Er is nog nooit een training bewaard.
            return Inhoud(bewaard: [], mislukt: [])
        } catch {
            return Inhoud(
                bewaard: [],
                mislukt: [.init(bestand: plek.lastPathComponent, reden: error.localizedDescription)])
        }
        var bewaard: [Bewaard] = []
        var mislukt: [Trainingenmap.Mislukt] = []
        for bestand in bestanden where bestand.pathExtension.lowercased() == Self.soort {
            let naam = bestand.lastPathComponent
            do {
                bewaard.append(
                    Bewaard(bestand: naam, ontwerp: try Ontwerp.lees(Data(contentsOf: bestand))))
            } catch {
                mislukt.append(.init(bestand: naam, reden: error.localizedDescription))
            }
        }
        return Inhoud(
            bewaard: bewaard.sorted {
                let volgorde = $0.ontwerp.naam.localizedStandardCompare($1.ontwerp.naam)
                return volgorde == .orderedSame
                    ? $0.bestand < $1.bestand : volgorde == .orderedAscending
            },
            mislukt: mislukt.sorted { $0.bestand < $1.bestand })
    }

    /// Bewaart een nieuwe training, of vervangt het genoemde bestand.
    ///
    /// Het oude bestand verdwijnt pas als het nieuwe er helemaal staat. Lukt
    /// het niet, dan is het oude dus nog heel.
    /// - Returns: de naam van het bestand.
    public func bewaar(_ ontwerp: Ontwerp, als bestaand: String? = nil) throws -> String {
        let data = try ontwerp.bestandsinhoud()
        // Schrijf nooit iets wat de app daarna niet meer kan openen.
        _ = try Ontwerp.lees(data)
        try FileManager.default.createDirectory(at: plek, withIntermediateDirectories: true)
        let bestand = bestaand ?? Self.nieuweNaam(voor: ontwerp.naam)
        try data.write(to: plek.appending(path: bestand), options: .atomic)
        return bestand
    }

    public func verwijder(_ bestand: String) throws {
        try gooiWeg(plek.appending(path: bestand))
    }

    /// Herkenbaar in Finder, en altijd uniek.
    private static func nieuweNaam(voor naam: String) -> String {
        let letters = naam.unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0) || $0 == " " || $0 == "-"
        }
        // Kort, want een bestandsnaam mag hoogstens 255 bytes zijn.
        let begin = String(String.UnicodeScalarView(letters.prefix(24)))
            .trimmingCharacters(in: .whitespaces)
        return "\(begin.isEmpty ? "Training" : begin) \(UUID().uuidString.prefix(8)).\(soort)"
    }
}
