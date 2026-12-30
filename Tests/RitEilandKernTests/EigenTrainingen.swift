import Foundation
import RitEilandKern
import Testing

/// De 10 trainingen uit `trainingen/`, met wat erin hoort te staan.
///
/// De verwachting komt uit de afspraak en niet uit de bestanden: 2 min 80 W,
/// 3 min 100 W, een aantal keer 8 min laag en 2 min hoog, 3 min 100 W, 2 min 80 W.
struct EigenTraining: Sendable, CustomTestStringConvertible {
    let naam: String
    let minuten: Int
    let laag: Int
    let hoog: Int

    static let map = URL(filePath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "trainingen")

    static let alle = [
        (30, 110, 125), (40, 110, 125), (40, 120, 135), (50, 120, 135), (50, 125, 140),
        (60, 120, 135), (60, 125, 140), (70, 120, 135), (70, 125, 140), (80, 125, 140),
    ].map { EigenTraining(naam: "\($0)min \($1)-\($2)W", minuten: $0, laag: $1, hoog: $2) }

    var blokken: [(seconden: Int, watt: Int)] {
        let herhalingen = Array(repeating: [(480, laag), (120, hoog)], count: (minuten - 10) / 10)
        return [(120, 80), (180, 100)] + herhalingen.flatMap { $0 } + [(180, 100), (120, 80)]
    }

    func lees() throws -> Training {
        let bestand = "\(naam.replacingOccurrences(of: " ", with: "_")).zwo"
        return try Zwo.lees(Data(contentsOf: Self.map.appending(path: bestand)))
    }

    var testDescription: String { naam }
}
