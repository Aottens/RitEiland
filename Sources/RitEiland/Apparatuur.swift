import Foundation
import Observation
import RitEilandKern
import TrainerBluetooth

/// De instellingen, de gekozen trainer, de gekozen hartslagmeter en de gekozen
/// shifters. Het instellingenvenster toont dit.
@MainActor
@Observable
final class Apparatuur {
    var instellingen: Instellingen { didSet { opslag.bewaar(instellingen) } }

    /// Van de trainer.
    private(set) var toestand = Trainertoestand.los
    private(set) var hartslagtoestand = Trainertoestand.los
    /// Per gekozen shifter.
    private(set) var shiftertoestanden: [UUID: Shiftertoestand] = [:]
    let trainers: Zoeklijst
    let hartslagmeters: Zoeklijst
    let shifters: Zoeklijst

    /// Leeg als er geen trainer is gekozen.
    @ObservationIgnored private(set) var trainer: FtmsTrainer?
    /// Leeg als er geen hartslagmeter is gekozen.
    @ObservationIgnored private(set) var hartslagmeter: Hartslagmeter?
    @ObservationIgnored private var verbondenShifters: [UUID: Shifter] = [:]
    @ObservationIgnored private var drukfilter = Drukfilter()
    @ObservationIgnored private let tijd = FtmsTrainer.systeemtijd()
    /// Wat een druk op een shifter doet. Leeg buiten een rit: een druk doet dan niets.
    @ObservationIgnored private var bijStap: (@MainActor (Schakelstap) -> Void)?
    /// Wacht tot een gestopte rit klaar is met de trainer.
    @ObservationIgnored var wachtOpRit: @MainActor () async -> Void = {}

    @ObservationIgnored private let opslag: Instellingenopslag
    @ObservationIgnored private let maakRadio: (UUID) -> any Trainerradio
    @ObservationIgnored private let maakHartslagradio: (UUID) -> any Apparaatradio
    @ObservationIgnored private let maakShifterradio: (UUID) -> any Trainerradio
    @ObservationIgnored private let limieten: FtmsTrainer.Limieten
    @ObservationIgnored private let hartslaglimieten: Hartslagmeter.Limieten
    @ObservationIgnored private let shifterlimieten: Shifter.Limieten

    init(
        opslag: Instellingenopslag, zoeker: any Apparaatzoeker = BluetoothZoeker(.trainer),
        hartslagzoeker: any Apparaatzoeker = BluetoothZoeker(.hartslagmeter),
        shifterzoeker: any Apparaatzoeker = BluetoothZoeker(.shifter),
        maakRadio: @escaping (UUID) -> any Trainerradio = { BluetoothRadio(id: $0) },
        maakHartslagradio: @escaping (UUID) -> any Apparaatradio = {
            BluetoothRadio(id: $0, soort: .hartslagmeter)
        },
        maakShifterradio: @escaping (UUID) -> any Trainerradio = {
            BluetoothRadio(id: $0, soort: .shifter)
        },
        limieten: FtmsTrainer.Limieten = .init(),
        hartslaglimieten: Hartslagmeter.Limieten = .init(),
        shifterlimieten: Shifter.Limieten = .init(), zoektijd: Duration = .seconds(30)
    ) {
        self.opslag = opslag
        trainers = Zoeklijst(zoeker, zoektijd: zoektijd)
        hartslagmeters = Zoeklijst(hartslagzoeker, zoektijd: zoektijd)
        shifters = Zoeklijst(shifterzoeker, zoektijd: zoektijd)
        self.maakRadio = maakRadio
        self.maakHartslagradio = maakHartslagradio
        self.maakShifterradio = maakShifterradio
        self.limieten = limieten
        self.hartslaglimieten = hartslaglimieten
        self.shifterlimieten = shifterlimieten
        instellingen = opslag.lees()
    }

    /// Verbindt met de bewaarde apparaten. Zonder keuze blijft Bluetooth dicht.
    func begin() {
        if let bewaard = instellingen.trainer, trainer == nil { verbind(met: bewaard) }
        if let bewaard = instellingen.hartslagmeter, hartslagmeter == nil {
            verbindHartslagmeter(bewaard)
        }
        for bewaard in instellingen.shifters where verbondenShifters[bewaard.id] == nil {
            verbindShifter(bewaard)
        }
    }

    func stopMetZoeken() {
        trainers.stop()
        hartslagmeters.stop()
        shifters.stop()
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

    // MARK: Shifters

    /// Er kunnen er meer tegelijk zijn.
    func kiesShifter(_ keuze: GevondenApparaat) {
        // Nog een keer kiezen probeert het opnieuw als verbinden was gestopt.
        if let shifter = verbondenShifters[keuze.id] {
            Task { await shifter.houdVerbonden() }
            return
        }
        instellingen.shifters.append(keuze)
        verbindShifter(keuze)
    }

    func vergeetShifter(_ keuze: GevondenApparaat) {
        instellingen.shifters.removeAll { $0.id == keuze.id }
        shiftertoestanden[keuze.id] = nil
        guard let oud = verbondenShifters.removeValue(forKey: keuze.id) else { return }
        Task { await oud.verbreek() }
    }

    /// Vanaf nu doet een druk op een shifter dit, tot `stopSchakelen`.
    func beginSchakelen(_ bijStap: @escaping @MainActor (Schakelstap) -> Void) {
        self.bijStap = bijStap
        houdShiftersWakker(true)
    }

    func stopSchakelen() {
        bijStap = nil
        houdShiftersWakker(false)
    }

    /// Voor het afsluiten van de app. Wacht nergens op.
    func maakShiftersLos() {
        for shifter in verbondenShifters.values { Task { await shifter.verbreek() } }
    }

    private func houdShiftersWakker(_ aan: Bool) {
        for shifter in verbondenShifters.values { shifter.houdWakker(aan) }
    }

    private func verbindShifter(_ keuze: GevondenApparaat) {
        let shifter = Shifter(radio: maakShifterradio(keuze.id), limieten: shifterlimieten)
        verbondenShifters[keuze.id] = shifter
        shiftertoestanden[keuze.id] = .los
        shifter.houdWakker(bijStap != nil)
        Task { [weak self, toestanden = shifter.toestanden] in
            for await toestand in toestanden {
                guard let self, self.verbondenShifters[keuze.id] === shifter else { return }
                self.shiftertoestanden[keuze.id] = toestand
            }
        }
        // Houdt de shifter zelf niet vast: `stappen` eindigt pas als die weg is.
        Task { [weak self, weak shifter, stappen = shifter.stappen] in
            for await stap in stappen {
                guard let self, let shifter, self.verbondenShifters[keuze.id] === shifter
                else { return }
                if self.drukfilter.telt(stap, van: keuze.id, op: self.tijd()) { self.bijStap?(stap) }
            }
        }
        Task { await shifter.houdVerbonden() }
    }
}
