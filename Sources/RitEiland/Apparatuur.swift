import Foundation
import Observation
import RitEilandKern
import TrainerBluetooth

/// De instellingen, de gekozen trainer en de gekozen hartslagmeter. Het
/// instellingenvenster toont dit.
@MainActor
@Observable
final class Apparatuur {
    var instellingen: Instellingen { didSet { opslag.bewaar(instellingen) } }

    /// Van de trainer.
    private(set) var toestand = Trainertoestand.los
    private(set) var hartslagtoestand = Trainertoestand.los
    let trainers: Zoeklijst
    let hartslagmeters: Zoeklijst

    /// Leeg als er geen trainer is gekozen.
    @ObservationIgnored private(set) var trainer: FtmsTrainer?
    /// Leeg als er geen hartslagmeter is gekozen.
    @ObservationIgnored private(set) var hartslagmeter: Hartslagmeter?
    /// Wacht tot een gestopte rit klaar is met de trainer.
    @ObservationIgnored var wachtOpRit: @MainActor () async -> Void = {}

    @ObservationIgnored private let opslag: Instellingenopslag
    @ObservationIgnored private let maakRadio: (UUID) -> any Trainerradio
    @ObservationIgnored private let maakHartslagradio: (UUID) -> any Apparaatradio
    @ObservationIgnored private let limieten: FtmsTrainer.Limieten
    @ObservationIgnored private let hartslaglimieten: Hartslagmeter.Limieten

    init(
        opslag: Instellingenopslag, zoeker: any Apparaatzoeker = BluetoothZoeker(.trainer),
        hartslagzoeker: any Apparaatzoeker = BluetoothZoeker(.hartslagmeter),
        maakRadio: @escaping (UUID) -> any Trainerradio = { BluetoothRadio(id: $0) },
        maakHartslagradio: @escaping (UUID) -> any Apparaatradio = {
            BluetoothRadio(id: $0, soort: .hartslagmeter)
        },
        limieten: FtmsTrainer.Limieten = .init(),
        hartslaglimieten: Hartslagmeter.Limieten = .init(), zoektijd: Duration = .seconds(30)
    ) {
        self.opslag = opslag
        trainers = Zoeklijst(zoeker, zoektijd: zoektijd)
        hartslagmeters = Zoeklijst(hartslagzoeker, zoektijd: zoektijd)
        self.maakRadio = maakRadio
        self.maakHartslagradio = maakHartslagradio
        self.limieten = limieten
        self.hartslaglimieten = hartslaglimieten
        instellingen = opslag.lees()
    }

    /// Verbindt met de bewaarde apparaten. Zonder keuze blijft Bluetooth dicht.
    func begin() {
        if let bewaard = instellingen.trainer, trainer == nil { verbind(met: bewaard) }
        if let bewaard = instellingen.hartslagmeter, hartslagmeter == nil {
            verbindHartslagmeter(bewaard)
        }
    }

    func stopMetZoeken() {
        trainers.stop()
        hartslagmeters.stop()
    }

    // MARK: Trainer

    func kies(_ keuze: GevondenApparaat) {
        trainers.stop()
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

    private func verbind(met keuze: GevondenApparaat) {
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

    // MARK: Hartslagmeter

    func kiesHartslagmeter(_ keuze: GevondenApparaat) {
        hartslagmeters.stop()
        guard instellingen.hartslagmeter?.id != keuze.id || hartslagmeter == nil else { return }
        maakHartslagmeterLos()
        instellingen.hartslagmeter = keuze
        verbindHartslagmeter(keuze)
    }

    /// Daarna heeft een rit geen hartslag meer.
    func vergeetHartslagmeter() {
        maakHartslagmeterLos()
        instellingen.hartslagmeter = nil
    }

    private func verbindHartslagmeter(_ keuze: GevondenApparaat) {
        let meter = Hartslagmeter(radio: maakHartslagradio(keuze.id), limieten: hartslaglimieten)
        hartslagmeter = meter
        Task { [weak self, toestanden = meter.toestanden] in
            for await toestand in toestanden {
                guard let self, self.hartslagmeter === meter else { return }
                self.hartslagtoestand = toestand
            }
        }
        Task { await meter.houdVerbonden() }
    }

    private func maakHartslagmeterLos() {
        guard let oud = hartslagmeter else { return }
        hartslagmeter = nil
        hartslagtoestand = .los
        Task { await oud.verbreek() }
    }
}
