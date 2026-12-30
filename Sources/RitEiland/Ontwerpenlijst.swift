import AppKit
import Observation
import RitEilandKern

/// De zelfgemaakte trainingen in het hoofdvenster.
@MainActor
@Observable
final class Ontwerpenlijst {
    private(set) var bewaard: [Ontwerpmap.Bewaard] = []
    /// Bestanden die niet te lezen zijn.
    private(set) var mislukt: [Trainingenmap.Mislukt] = []
    var verwijderfout: String?

    @ObservationIgnored private let map: Ontwerpmap

    init(_ map: Ontwerpmap) {
        self.map = map
        leesOpnieuw()
    }

    /// - Returns: de naam van het bestand.
    func bewaar(_ ontwerp: Ontwerp, als bestand: String?) throws -> String {
        let bestand = try map.bewaar(ontwerp, als: bestand)
        leesOpnieuw()
        return bestand
    }

    func verwijder(_ bestand: String) {
        do { try map.verwijder(bestand) } catch { verwijderfout = error.localizedDescription }
        leesOpnieuw()
    }

    func toonInFinder(_ bestand: String) {
        let plek = map.plek.appending(path: bestand)
        // Is de map zelf niet te lezen, dan is dat de map om te tonen.
        NSWorkspace.shared.activateFileViewerSelecting([
            FileManager.default.fileExists(atPath: plek.path) ? plek : map.plek
        ])
    }

    private func leesOpnieuw() {
        let inhoud = map.lees()
        bewaard = inhoud.bewaard
        mislukt = inhoud.mislukt
    }
}
