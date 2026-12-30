import Foundation

public enum Zwofout: Error, Equatable, LocalizedError {
    case geenLeesbaarBestand
    case geenBlokken
    /// Een soort blok dat de app nog niet kent, zoals een opbouw.
    case onbekendBlok(String)
    case ongeldigBlok(nummer: Int, veld: String)
    /// De lengte van de blokken staat in meters in plaats van seconden.
    case inAfstand
    case meerDanEenTraining

    public var errorDescription: String? {
        switch self {
        case .geenLeesbaarBestand: "Dit is geen leesbaar .zwo-bestand."
        case .geenBlokken: "Er staan geen blokken in."
        case .onbekendBlok(let soort): "Het blok \(soort) kan de app nog niet rijden."
        case .ongeldigBlok(let nummer, let veld): "Blok \(nummer) heeft een ongeldige \(veld)."
        case .inAfstand: "De blokken staan in meters. De app kan alleen tijd rijden."
        case .meerDanEenTraining: "Er staat meer dan één training in."
        }
    }
}

/// Leest een .zwo-bestand.
///
/// Kan de app iets niet rijden, dan is dat een fout. Een blok stilletjes
/// overslaan zou de training korter of lichter maken.
public enum Zwo {
    public static func lees(_ data: Data) throws(Zwofout) -> Training {
        let lezer = Lezer()
        let parser = XMLParser(data: data)
        parser.delegate = lezer
        let gelukt = parser.parse()
        if let fout = lezer.fout { throw fout }
        guard gelukt, lezer.isTraining else { throw .geenLeesbaarBestand }
        if lezer.duursoort.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "distance" {
            throw .inAfstand
        }
        guard lezer.trainingen <= 1 else { throw .meerDanEenTraining }
        guard !lezer.blokken.isEmpty else { throw .geenBlokken }
        return Training(
            naam: lezer.naam.trimmingCharacters(in: .whitespacesAndNewlines),
            beschrijving: lezer.beschrijving.trimmingCharacters(in: .whitespacesAndNewlines),
            blokken: lezer.blokken)
    }
}

private final class Lezer: NSObject, XMLParserDelegate {
    var naam = ""
    var beschrijving = ""
    var duursoort = ""
    var trainingen = 0
    var blokken: [Blok] = []
    var isTraining = false
    var fout: Zwofout?
    private var pad: [String] = []

    func parser(
        _ parser: XMLParser, didStartElement element: String, namespaceURI: String?,
        qualifiedName: String?, attributes: [String: String]
    ) {
        if pad.isEmpty { isTraining = element == "workout_file" }
        if pad == ["workout_file"], element == "workout" { trainingen += 1 }
        if pad == ["workout_file", "workout"] {
            do throws(Zwofout) {
                blokken.append(try blok(element, attributes))
            } catch {
                fout = error
                parser.abortParsing()
            }
        }
        pad.append(element)
    }

    func parser(
        _ parser: XMLParser, didEndElement element: String, namespaceURI: String?,
        qualifiedName: String?
    ) {
        pad.removeLast()
    }

    func parser(_ parser: XMLParser, foundCharacters tekst: String) {
        if pad == ["workout_file", "name"] { naam += tekst }
        if pad == ["workout_file", "description"] { beschrijving += tekst }
        if pad == ["workout_file", "durationType"] { duursoort += tekst }
    }

    private func blok(_ soort: String, _ velden: [String: String]) throws(Zwofout) -> Blok {
        guard soort == "SteadyState" else { throw .onbekendBlok(soort) }
        let nummer = blokken.count + 1
        // Ruime grenzen: hoogstens een dag, en hoogstens 10 keer de FTP.
        guard let duur = velden["Duration"].flatMap(Double.init), (1...86_400).contains(duur)
        else { throw .ongeldigBlok(nummer: nummer, veld: "duur") }
        guard let deel = velden["Power"].flatMap(Double.init), deel > 0, deel <= 10
        else { throw .ongeldigBlok(nummer: nummer, veld: "Power") }
        // Cadans is alleen een advies. Een rare waarde telt als geen advies.
        let cadans = velden["Cadence"].flatMap(Double.init)
            .flatMap { (1...250).contains($0) ? Int($0.rounded()) : nil }
        return Blok(duur: .seconds(duur), deelVanFTP: deel, cadans: cadans)
    }
}
