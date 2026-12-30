import Foundation
import Observation
import RitEilandKern
import TrainerBluetooth

/// De instellingen en de gekozen trainer. Het instellingenvenster toont dit.
@MainActor
@Observable
final class Apparatuur {
    var instellingen: Instellingen { didSet { opslag.bewaar(instellingen) } }

    private(set) var toestand = Trainertoestand.los
    private(set) var gevonden: [GevondenTrainer] = []
    private(set) var zoekt = false
    private(set) var zoekfout: Trainerfout?

    /// Leeg als er geen trainer is gekozen.
    @ObservationIgnored private(set) var trainer: FtmsTrainer?
    /// Wacht tot een gestopte rit klaar is met de trainer.
    @ObservationIgnored var wachtOpRit: @MainActor () async -> Void = {}

    @ObservationIgnored private let opslag: Instellingenopslag
    @ObservationIgnored private let zoeker: any Trainerzoeker
    @ObservationIgnored private let maakRadio: (UUID) -> any Trainerradio
    @ObservationIgnored private let limieten: FtmsTrainer.Limieten
    @ObservationIgnored private let zoektijd: Duration
    @ObservationIgnored private var zoektaak: Task<Void, Never>?

    init(
        opslag: Instellingenopslag, zoeker: any Trainerzoeker = BluetoothZoeker(),
        maakRadio: @escaping (UUID) -> any Trainerradio = { BluetoothRadio(id: $0) },
        limieten: FtmsTrainer.Limieten = .init(), zoektijd: Duration = .seconds(30)
    ) {
        self.opslag = opslag
        self.zoeker = zoeker
        self.maakRadio = maakRadio
        self.limieten = limieten
        self.zoektijd = zoektijd
        instellingen = opslag.lees()
    }

    // MARK: Trainer

    /// Verbindt met de bewaarde trainer. Zonder gekozen trainer blijft Bluetooth dicht.
    func begin() {
        if let bewaard = instellingen.trainer, trainer == nil { verbind(met: bewaard) }
    }

    func kies(_ keuze: GevondenTrainer) {
        stopMetZoeken()
        // Nog een keer kiezen probeert het opnieuw als verbinden was gestopt.
        if instellingen.trainer?.id == keuze.id, let trainer {
            Task { await trainer.houdVerbonden() }
            return
        }
        maakLos()
        instellingen.trainer = keuze
        verbind(met: keuze)
    }

    /// Daarna loopt een rit weer op de nagebootste trainer.
    func vergeetTrainer() {
        maakLos()
        instellingen.trainer = nil
    }

    private func verbind(met keuze: GevondenTrainer) {
        let trainer = FtmsTrainer(radio: maakRadio(keuze.id), limieten: limieten)
        self.trainer = trainer
        Task { [weak self, toestanden = trainer.toestanden] in
            for await toestand in toestanden {
                guard let self, self.trainer === trainer else { return }
                self.toestand = toestand
            }
        }
        Task { await trainer.houdVerbonden() }
    }

    private func maakLos() {
        guard let oud = trainer else { return }
        trainer = nil
        toestand = .los
        Task { [wachtOpRit] in
            await wachtOpRit()
            await oud.verbreek()
        }
    }

    // MARK: Zoeken

    func zoek() {
        stopMetZoeken()
        gevonden = []
        zoekfout = nil
        zoekt = true
        zoektaak = Task { [weak self, zoeker, zoektijd] in
            let einde = Task { [weak self] in
                try? await Task.sleep(for: zoektijd)
                if !Task.isCancelled { self?.stopMetZoeken() }
            }
            for await bericht in zoeker.zoek() { self?.verwerk(bericht) }
            einde.cancel()
            if !Task.isCancelled { self?.zoekt = false }
        }
    }

    func stopMetZoeken() {
        zoektaak?.cancel()
        zoektaak = nil
        zoekt = false
    }

    private func verwerk(_ bericht: Zoekbericht) {
        guard zoekt else { return }
        switch bericht {
        case .gevonden(let nieuw):
            zoekfout = nil
            if let plek = gevonden.firstIndex(where: { $0.id == nieuw.id }) {
                gevonden[plek] = nieuw
            } else {
                gevonden.append(nieuw)
            }
        case .mislukt(let fout): zoekfout = fout
        }
    }
}
