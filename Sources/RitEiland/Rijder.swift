import EilandBeeld
import EilandVenster
import Foundation
import Observation
import RitEilandKern

/// Verbindt de vensters met een rit: starten, bedienen en stoppen.
@MainActor
@Observable
final class Rijder {
    /// Nog vast. Stap 3 maakt de FTP instelbaar.
    let ftp = 195
    let map: Trainingenmap

    /// De training die nu rijdt.
    private(set) var training: Training?
    private(set) var beeld: Ritbeeld?
    private(set) var melding: String?

    // Loopt niet door als de Mac slaapt. De rit staat dan dus stil.
    @ObservationIgnored private let klok = SuspendingClock()
    @ObservationIgnored private let maakTrainer: @MainActor () -> any Trainer
    @ObservationIgnored private let stand = Eilandstand(waardes: .voorbeeld)
    @ObservationIgnored private var speler: Ritspeler<SuspendingClock>?
    @ObservationIgnored private var taak: Task<Void, Never>?
    /// Zo kan een oude rit die nog afloopt een nieuwe niet storen.
    @ObservationIgnored private var ritnummer = 0
    @ObservationIgnored private var activiteit: (any NSObjectProtocol)?
    /// Wat de knoppen in het eiland doen.
    @ObservationIgnored private(set) lazy var acties = EilandActies(
        lichter: { [unowned self] in lichter() },
        zwaarder: { [unowned self] in zwaarder() },
        pauzeOfVerder: { [unowned self] in pauzeOfVerder() },
        stop: { [unowned self] in stop() })
    @ObservationIgnored private(set) lazy var venster = EilandVenster(stand: stand, acties: acties)
    /// Zo lang blijft het eiland na de laatste seconde staan, met "klaar".
    @ObservationIgnored private let nabeeld: Duration

    init(
        map: Trainingenmap, nabeeld: Duration = .seconds(10),
        maakTrainer: @escaping @MainActor () -> any Trainer = { Rijder.nagebootst() }
    ) {
        self.map = map
        self.nabeeld = nabeeld
        self.maakTrainer = maakTrainer
    }

    /// Er is nog geen Bluetooth. Stap 3 voegt de echte trainer toe.
    static func nagebootst() -> any Trainer {
        let klok = SuspendingClock()
        let begin = klok.now
        return NagebootsteTrainer(tijd: { begin.duration(to: klok.now) })
    }

    var isBezig: Bool { training != nil }

    func start(_ training: Training) {
        guard !isBezig else { return }
        self.training = training
        beeld = nil
        melding = nil
        ritnummer += 1
        let nummer = ritnummer
        let speler = Ritspeler(
            rit: Rit(training: training, ftp: ftp), trainer: maakTrainer(), klok: klok)
        self.speler = speler
        // Anders remt macOS de app af zodra een video schermvullend speelt,
        // of gaat het scherm uit tijdens de rit.
        activiteit = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Er loopt een rit")
        // De vorige rit zet de trainer nog op het rustdoel. Zonder wachten kan
        // dat na het eerste doel van deze rit aankomen.
        let vorige = taak
        taak = Task { [weak self, klok, nabeeld] in
            await vorige?.value
            do {
                try await speler.speel { [weak self] beeld in await self?.toon(beeld, van: nummer) }
                if !Task.isCancelled { try? await klok.sleep(for: nabeeld) }
                self?.rondAf(nummer, melding: "Klaar: \(training.naam)")
            } catch {
                self?.rondAf(nummer, melding: "De trainer is niet te vinden.")
            }
        }
    }

    func lichter() {
        guard let speler else { return }
        Task { await speler.lichter() }
    }

    func zwaarder() {
        guard let speler else { return }
        Task { await speler.zwaarder() }
    }

    func pauzeOfVerder() {
        guard let speler else { return }
        Task { await speler.pauzeOfVerder() }
    }

    func stop() {
        guard isBezig else { return }
        taak?.cancel()
        rondAf(ritnummer, melding: nil)
    }

    private func toon(_ beeld: Ritbeeld, van nummer: Int) {
        guard nummer == ritnummer, isBezig else { return }
        self.beeld = beeld
        stand.waardes = beeld.waardes
        stand.isPauze = beeld.isPauze
        if !venster.isZichtbaar { venster.toon() }
    }

    private func rondAf(_ nummer: Int, melding: String?) {
        guard nummer == ritnummer, isBezig else { return }
        self.melding = melding
        venster.verberg()
        training = nil
        beeld = nil
        speler = nil
        if let activiteit { ProcessInfo.processInfo.endActivity(activiteit) }
        activiteit = nil
    }
}
