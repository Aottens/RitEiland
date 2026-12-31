import Foundation
import Observation
import RitEilandKern

/// Zoekt apparaten van één soort en houdt bij wat er is gevonden.
@MainActor
@Observable
final class Zoeklijst {
    private(set) var gevonden: [GevondenApparaat] = []
    private(set) var zoekt = false
    private(set) var fout: Trainerfout?

    @ObservationIgnored private let zoeker: any Apparaatzoeker
    @ObservationIgnored private let zoektijd: Duration
    @ObservationIgnored private var taak: Task<Void, Never>?

    init(_ zoeker: any Apparaatzoeker, zoektijd: Duration) {
        self.zoeker = zoeker
        self.zoektijd = zoektijd
    }

    func zoek() {
        stop()
        gevonden = []
        fout = nil
        zoekt = true
        taak = Task { [weak self, zoeker, zoektijd] in
            let einde = Task { [weak self] in
                try? await Task.sleep(for: zoektijd)
                if !Task.isCancelled { self?.stop() }
            }
            for await bericht in zoeker.zoek() { self?.verwerk(bericht) }
            einde.cancel()
            if !Task.isCancelled { self?.zoekt = false }
        }
    }

    func stop() {
        taak?.cancel()
        taak = nil
        zoekt = false
    }

    private func verwerk(_ bericht: Zoekbericht) {
        guard zoekt else { return }
        switch bericht {
        case .gevonden(let nieuw):
            fout = nil
            if let plek = gevonden.firstIndex(where: { $0.id == nieuw.id }) {
                gevonden[plek] = nieuw
            } else {
                gevonden.append(nieuw)
            }
        case .mislukt(let nieuw): fout = nieuw
        }
    }
}
