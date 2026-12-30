import Foundation

/// Alle .zwo-bestanden uit één map.
public struct Trainingenmap: Sendable {
    public struct Mislukt: Equatable, Sendable {
        public let bestand: String
        public let reden: String
    }

    /// Op naam, met getallen op waarde: 30min komt voor 100min.
    public let trainingen: [Training]
    /// Bestanden die niet te lezen waren. De app laat deze ook zien.
    public let mislukt: [Mislukt]

    public init(_ map: URL) {
        let bestanden = (try? FileManager.default.contentsOfDirectory(
            at: map, includingPropertiesForKeys: nil)) ?? []
        var trainingen: [Training] = []
        var mislukt: [Mislukt] = []
        for bestand in bestanden.sorted(by: {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }) where bestand.pathExtension.lowercased() == "zwo" {
            do {
                var training = try Zwo.lees(Data(contentsOf: bestand))
                if training.naam.isEmpty {
                    training.naam = bestand.deletingPathExtension().lastPathComponent
                }
                trainingen.append(training)
            } catch {
                mislukt.append(
                    Mislukt(bestand: bestand.lastPathComponent, reden: error.localizedDescription))
            }
        }
        self.trainingen = trainingen
        self.mislukt = mislukt
    }
}
