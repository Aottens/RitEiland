import EilandBeeld
import EilandVenster
import Foundation
import Observation
import RitEilandKern
import Sneltoetsen

/// Verbindt de vensters met een rit: starten, bedienen en stoppen.
@MainActor
@Observable
final class Rijder {
    let map: Trainingenmap
    let apparatuur: Apparatuur
    /// Hier komen de ritten als .fit te staan.
    let ritmap: Ritmap

    /// De training die nu rijdt.
    private(set) var training: Training?
    private(set) var beeld: Ritbeeld?
    private(set) var melding: String?
    /// Van de laatste trainertest die helemaal is gereden.
    private(set) var testuitslag: Testuitslag?
    /// Sneltoetsen die deze rit niet werken, omdat ze al bezet zijn.
    private(set) var bezetteToetsen: Set<Sneltoets> = []
    /// De laatste rit die als .fit is bewaard.
    private(set) var bewaard: BewaardeRit?
    /// Waarom de lopende rit nu niet op schijf komt.
    private(set) var logfout: String?
    /// Waarom een gestopte rit nog geen .fit heeft. Opnieuw proberen kan.
    private(set) var bewaarfout: String?
    /// Een gestopte rit staat niet helemaal op schijf. Sluit de app, dan is hij weg.
    private(set) var isAlleenInGeheugen = false
    /// Waarom een rit van voor een crash niet te herstellen is.
    private(set) var herstelfout: String?

    // Loopt niet door als de Mac slaapt. De rit staat dan dus stil.
    @ObservationIgnored private let klok = SuspendingClock()
    @ObservationIgnored private let maakTrainer: (@MainActor () -> any Trainer)?
    @ObservationIgnored private let toetsenbord: any Toetsenbord
    @ObservationIgnored private let stand = Eilandstand(waardes: .voorbeeld)
    @ObservationIgnored private var speler: Ritspeler<SuspendingClock>?
    @ObservationIgnored private var taak: Task<Void, Never>?
    @ObservationIgnored private var testmeter: Trainertest?
    @ObservationIgnored private var opname: Ritopname?
    /// Gestopte ritten die nog geen .fit hebben.
    @ObservationIgnored private var teBewaren: [Ritopname] = []
    /// Schrijft de .fit van gestopte ritten, een voor een.
    @ObservationIgnored private var bewaartaak: Task<Void, Never>?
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
        naarNul: { [unowned self] in zetVerschilTerug() },
        pauzeOfVerder: { [unowned self] in pauzeOfVerder() },
        stop: { [unowned self] in stop() })
    @ObservationIgnored private(set) lazy var venster = EilandVenster(stand: stand, acties: acties)
    /// Zo lang blijft het eiland na de laatste seconde staan, met "klaar".
    @ObservationIgnored private let nabeeld: Duration

    /// - Parameter maakTrainer: alleen voor tests. Standaard is het de gekozen
    ///   trainer, en zonder keuze een nagebootste.
    init(
        map: Trainingenmap, apparatuur: Apparatuur, ritmap: Ritmap,
        toetsenbord: any Toetsenbord,
        nabeeld: Duration = .seconds(10),
        maakTrainer: (@MainActor () -> any Trainer)? = nil
    ) {
        self.map = map
        self.apparatuur = apparatuur
        self.ritmap = ritmap
        self.toetsenbord = toetsenbord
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
    /// De gebruiker koos zelf Pauze. De knop is dan Verder.
    var isZelfGepauzeerd: Bool { beeld.map { $0.pauze == .zelf } ?? begintInPauze }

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
        let trainer = maakTrainer?() ?? apparatuur.trainer ?? Self.nagebootst()
        // Loopt door als de Mac slaapt, zodat de tijden in het bestand kloppen.
        let wandklok = ContinuousClock()
        let nul = wandklok.now
        logfout = nil
        bewaard = nil
        let opname = ritmap.begin(
            naam: training.naam, isNagebootst: !(trainer is FtmsTrainer),
            tijd: { nul.duration(to: wandklok.now) },
            bijFout: { [weak self] fout in
                Task { @MainActor in self?.meldLogboek(fout, van: nummer) }
            })
        self.opname = opname
        let speler = Ritspeler(
            rit: Rit(
                training: training, ftp: instellingen.ftp, grenzen: instellingen.grenzen,
                schakelstap: instellingen.schakelstap,
                rustwatt: instellingen.rustwatt, pauzeNa: .seconds(instellingen.pauzeNa),
                terugIn: .seconds(instellingen.terugIn)),
            trainer: trainer, klok: klok,
            hartslag: { [meter = apparatuur.hartslagmeter] in meter?.hartslag })
        self.speler = speler
        bezetteToetsen = toetsenbord.legVast([
            .zwaarder: { [weak self] in self?.zwaarder() },
            .lichter: { [weak self] in self?.lichter() },
        ])
        apparatuur.beginSchakelen { [weak self] stap in
            switch stap {
            case .zwaarder: self?.zwaarder()
            case .lichter: self?.lichter()
            }
        }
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
                try await speler.speel { [weak self] beeld in
                    opname.verwerk(beeld, van: training)
                    await self?.toon(beeld, van: nummer)
                }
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

    func zetVerschilTerug() {
        guard let speler else { return }
        Task { await speler.zetVerschilTerug() }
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
    /// rustdoel heeft, ook als hij nog terug moet komen. Daarna begint er geen nieuwe rit meer.
    func sluitAf() async {
        isAfgesloten = true
        stop()
        // Ook een rit die eerder niet te bewaren was. Voor het wachten op de
        // trainer, want dat kan langer duren dan de app open blijft.
        if !teBewaren.isEmpty { bewaarOpnieuw() }
        apparatuur.maakShiftersLos()
        await apparatuur.hartslagmeter?.verbreek()
        await taak?.value
        await apparatuur.trainer?.wachtOpOpenstaandDoel()
        await apparatuur.trainer?.verbreek()
        // Liep al sinds het stoppen. Een trainer die zwijgt, houdt dit dus niet op.
        await bewaartaak?.value
    }

    // MARK: Bewaren

    /// Maakt een .fit van ritten die door een crash zijn afgebroken.
    func herstelRitten() {
        let vorige = bewaartaak
        bewaartaak = Task { [ritmap] in
            await vorige?.value
            let herstel = await Task.detached { ritmap.herstel() }.value
            if let laatste = herstel.bewaard.last {
                bewaard = laatste
                melding = "Een afgebroken rit is alsnog bewaard."
            }
            if !herstel.mislukt.isEmpty {
                herstelfout = "Een afgebroken rit is niet te bewaren: "
                    + herstel.mislukt.joined(separator: " ")
            }
        }
    }

    /// Begint meteen, ook als de trainer nog op zijn rustdoel wacht.
    private func bewaar() {
        guard let opname else { return }
        self.opname = nil
        logfout = nil
        teBewaren.append(opname)
        bewaarOpnieuw()
    }

    /// Schrijft elke gestopte rit die nog geen .fit heeft. Wat niet lukt, blijft
    /// in het geheugen tot het wel lukt of de app sluit.
    @discardableResult
    func bewaarOpnieuw() -> Task<Void, Never> {
        let vorige = bewaartaak
        let nummer = ritnummer
        let taak = Task {
            await vorige?.value
            var fouten: [Bewaarfout] = []
            for opname in teBewaren {
                do throws(Bewaarfout) {
                    if let rit = try await opname.rondAf() {
                        bewaard = rit
                    } else if nummer == ritnummer, melding == nil {
                        melding = "Niets bewaard: er is geen seconde gereden."
                    }
                    teBewaren.removeAll { $0 === opname }
                } catch {
                    fouten.append(error)
                }
            }
            isAlleenInGeheugen = !fouten.allSatisfy(\.staatInLogboek)
            bewaarfout = fouten.last.map {
                "De rit is niet als .fit bewaard. "
                    + (isAlleenInGeheugen
                        ? "Laat RitEiland open, anders ben je hem kwijt. "
                        : "Bij de volgende start probeert RitEiland het opnieuw. ")
                    + "Reden: \($0.reden)"
            }
        }
        bewaartaak = taak
        return taak
    }

    private func meldLogboek(_ fout: String?, van nummer: Int) {
        guard nummer == ritnummer, opname != nil else { return }
        logfout = fout.map {
            "De rit komt nu niet op schijf, maar loopt gewoon door. Reden: \($0)"
        }
    }

    private func toon(_ beeld: Ritbeeld, van nummer: Int) {
        guard nummer == ritnummer, isBezig else { return }
        self.beeld = beeld
        testmeter?.verwerk(beeld)
        // Het eiland blijft nog even staan, maar er valt niets meer te schakelen.
        if beeld.stand.isKlaar {
            stopSchakelen()
            bewaar()
        }
        if beeld.stand.isKlaar, let testmeter {
            testuitslag = Testuitslag(
                blokken: testmeter.uitslagen,
                isNagebootst: apparatuur.instellingen.trainer == nil)
        }
        stand.waardes = beeld.waardes
        stand.pauze = beeld.pauze
        if !venster.isZichtbaar { venster.toon() }
    }

    /// De sneltoetsen en de shifters doen daarna niets meer.
    private func stopSchakelen() {
        toetsenbord.geefVrij()
        apparatuur.stopSchakelen()
    }

    private func rondAf(_ nummer: Int, melding: String?) {
        guard nummer == ritnummer, isBezig else { return }
        self.melding = melding
        bewaar()
        stopSchakelen()
        bezetteToetsen = []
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
