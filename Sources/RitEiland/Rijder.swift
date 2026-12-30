import EilandBeeld
import EilandVenster
import Foundation
import Observation
import RitEilandKern

/// Verbindt de vensters met een rit: starten, bedienen en stoppen.
@MainActor
@Observable
final class Rijder {
    let map: Trainingenmap
    let apparatuur: Apparatuur

    /// De training die nu rijdt.
    private(set) var training: Training?
    private(set) var beeld: Ritbeeld?
    private(set) var melding: String?
    /// Van de laatste trainertest die helemaal is gereden.
    private(set) var testuitslag: Testuitslag?

    // Loopt niet door als de Mac slaapt. De rit staat dan dus stil.
    @ObservationIgnored private let klok = SuspendingClock()
    @ObservationIgnored private let maakTrainer: (@MainActor () -> any Trainer)?
    @ObservationIgnored private let stand = Eilandstand(waardes: .voorbeeld)
    @ObservationIgnored private var speler: Ritspeler<SuspendingClock>?
    @ObservationIgnored private var taak: Task<Void, Never>?
    @ObservationIgnored private var testmeter: Trainertest?
    /// Op Pauze geklikt terwijl de rit nog op de trainer wacht.
    private var begintInPauze = false
    @ObservationIgnored private var isAfgesloten = false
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

    /// - Parameter maakTrainer: alleen voor tests. Standaard is het de gekozen
    ///   trainer, en zonder keuze een nagebootste.
    init(
        map: Trainingenmap, apparatuur: Apparatuur, nabeeld: Duration = .seconds(10),
        maakTrainer: (@MainActor () -> any Trainer)? = nil
    ) {
        self.map = map
        self.apparatuur = apparatuur
        self.nabeeld = nabeeld
        self.maakTrainer = maakTrainer
        apparatuur.wachtOpRit = { [weak self] in await self?.taak?.value }
    }

    private static func nagebootst() -> any Trainer {
        let klok = SuspendingClock()
        let begin = klok.now
        return NagebootsteTrainer(tijd: { begin.duration(to: klok.now) })
    }

    var ftp: Int { apparatuur.instellingen.ftp }
    var trainertest: Training { Trainertest.training(ftp: ftp) }
    var isPauze: Bool { beeld?.isPauze ?? begintInPauze }

    var isBezig: Bool { training != nil }

    func start(_ training: Training) {
        guard !isBezig, !isAfgesloten else { return }
        let instellingen = apparatuur.instellingen
        self.training = training
        beeld = nil
        melding = nil
        begintInPauze = false
        testmeter = training == trainertest ? Trainertest() : nil
        ritnummer += 1
        let nummer = ritnummer
        let speler = Ritspeler(
            rit: Rit(
                training: training, ftp: instellingen.ftp, grenzen: instellingen.grenzen,
                schakelstap: instellingen.schakelstap),
            trainer: maakTrainer?() ?? apparatuur.trainer ?? Self.nagebootst(), klok: klok)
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
            do throws(Trainerfout) {
                try await speler.speel { [weak self] beeld in await self?.toon(beeld, van: nummer) }
                if !Task.isCancelled { try? await klok.sleep(for: nabeeld) }
                self?.rondAf(nummer, melding: "Klaar: \(training.naam)")
            } catch {
                self?.rondAf(nummer, melding: error.uitleg)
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
        if beeld == nil { begintInPauze.toggle() }
        Task { await speler.pauzeOfVerder() }
    }

    func stop() {
        guard isBezig else { return }
        taak?.cancel()
        rondAf(ritnummer, melding: nil)
    }

    /// Voor het afsluiten van de app: stopt de rit en wacht tot de trainer het
    /// rustdoel heeft. Daarna begint er geen nieuwe rit meer.
    func sluitAf() async {
        isAfgesloten = true
        stop()
        await taak?.value
        await apparatuur.trainer?.verbreek()
    }

    private func toon(_ beeld: Ritbeeld, van nummer: Int) {
        guard nummer == ritnummer, isBezig else { return }
        self.beeld = beeld
        testmeter?.verwerk(beeld)
        if beeld.stand.isKlaar, let testmeter {
            testuitslag = Testuitslag(
                blokken: testmeter.uitslagen,
                isNagebootst: apparatuur.instellingen.trainer == nil)
        }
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
        testmeter = nil
        if let activiteit { ProcessInfo.processInfo.endActivity(activiteit) }
        activiteit = nil
    }
}

struct Testuitslag: Equatable {
    let blokken: [Trainertest.Uitslag]
    let isNagebootst: Bool
}
