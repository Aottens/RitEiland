import AppKit
import Proefradio
import RitEilandKern
import SwiftUI
import Testing

@testable import RitEiland

struct Proefzoeker: Apparaatzoeker {
    var berichten: [Zoekbericht] = []
    func zoek() -> AsyncStream<Zoekbericht> {
        // Blijft open, net als echt zoeken.
        AsyncStream { uitvoer in berichten.forEach { uitvoer.yield($0) } }
    }
}

/// Snel opnieuw proberen, zodat een test niet lang duurt.
private let snelleHartslag: Hartslagmeter.Limieten = {
    var limieten = Hartslagmeter.Limieten()
    limieten.tussenPogingen = .milliseconds(20)
    return limieten
}()

private let snelleShifter: Shifter.Limieten = {
    var limieten = Shifter.Limieten()
    limieten.tussenPogingen = .milliseconds(20)
    limieten.tussenGroeten = .milliseconds(100)
    // Op een trage computer kan een onderbreking lang duren.
    limieten.zelfdeDruk = .seconds(60)
    return limieten
}()

/// Eigen plek voor de instellingen en nooit echte Bluetooth.
@MainActor
func proefapparatuur(
    opslag: Instellingenopslag? = nil, zoeker: Proefzoeker = Proefzoeker(),
    limieten: FtmsTrainer.Limieten = .init(), zoektijd: Duration = .seconds(30),
    radio: Proefradio = Proefradio(), hartslagzoeker: Proefzoeker = Proefzoeker(),
    hartslagradio: Proefhartslagmeter = Proefhartslagmeter(),
    shifterzoeker: Proefzoeker = Proefzoeker(),
    shifterradios: [UUID: Proefshifter] = [:]
) -> Apparatuur {
    Apparatuur(
        opslag: opslag ?? proefopslag(), zoeker: zoeker, hartslagzoeker: hartslagzoeker,
        shifterzoeker: shifterzoeker,
        maakRadio: { _ in radio }, maakHartslagradio: { _ in hartslagradio },
        maakShifterradio: { shifterradios[$0] ?? Proefshifter() },
        limieten: limieten, hartslaglimieten: snelleHartslag, shifterlimieten: snelleShifter,
        zoektijd: zoektijd)
}

/// Bewaart alleen in het geheugen.
func proefopslag() -> Instellingenopslag { Instellingenopslag(Geheugenplek()) }

private final class Geheugenplek: UserDefaults {
    private var waardes: [String: Any] = [:]
    override func data(forKey naam: String) -> Data? { waardes[naam] as? Data }
    override func set(_ waarde: Any?, forKey naam: String) { waardes[naam] = waarde }
}

let kickr = GevondenApparaat(id: UUID(), naam: "KICKR CORE 1234")

/// Wacht hoogstens 10 seconden.
@MainActor
func wachtTot(_ klopt: () -> Bool) async throws {
    for _ in 0..<500 where !klopt() { try await Task.sleep(for: .milliseconds(20)) }
    #expect(klopt())
}

@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct ApparatuurTests {
    private let leeg = Trainingenmap(URL(filePath: "/bestaat-niet"))
    private let lang = Training(
        naam: "Lang", blokken: [Blok(duur: .seconds(600), deelVanFTP: 100.0 / 195)])

    @Test func zoekenKiezenEnVerbonden() async throws {
        let opslag = proefopslag()
        let radio = Proefradio()
        let apparatuur = proefapparatuur(
            opslag: opslag,
            zoeker: Proefzoeker(berichten: [
                .gevonden(GevondenApparaat(id: kickr.id, naam: "Naamloos apparaat")),
                .gevonden(kickr),
            ]), radio: radio)
        apparatuur.trainers.zoek()
        try await wachtTot { apparatuur.trainers.gevonden == [kickr] }
        #expect(apparatuur.trainers.zoekt)

        apparatuur.kies(kickr)
        #expect(!apparatuur.trainers.zoekt)
        try await wachtTot { apparatuur.toestand == .verbonden }
        #expect(opslag.lees().trainer == kickr)

        apparatuur.vergeetTrainer()
        #expect(apparatuur.toestand == .los)
        #expect(opslag.lees().trainer == nil)
        try await wachtTot { !radio.isAangesloten }
    }

    @Test func zoekenStoptVanzelf() async throws {
        let apparatuur = proefapparatuur(zoektijd: .milliseconds(50))
        apparatuur.trainers.zoek()
        #expect(apparatuur.trainers.zoekt)
        try await wachtTot { !apparatuur.trainers.zoekt }
    }

    @Test func eenZoekfoutIsTeZien() async throws {
        let apparatuur = proefapparatuur(
            zoeker: Proefzoeker(berichten: [.mislukt(.bluetoothUit)]))
        apparatuur.trainers.zoek()
        try await wachtTot { apparatuur.trainers.fout == .bluetoothUit }
    }

    @Test func deBewaardeTrainerVerbindtBijHetOpenen() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(trainer: kickr))
        let apparatuur = proefapparatuur(opslag: opslag)
        apparatuur.begin()
        try await wachtTot { apparatuur.toestand == .verbonden }
    }

    /// Dan komt er ook geen vraag om toestemming.
    @Test func zonderKeuzeBlijftBluetoothDicht() {
        let apparatuur = Apparatuur(
            opslag: proefopslag(), zoeker: Proefzoeker(),
            maakRadio: { _ in
                Issue.record("er mag geen radio komen")
                return Proefradio()
            },
            maakHartslagradio: { _ in
                Issue.record("er mag geen radio komen")
                return Proefhartslagmeter()
            })
        apparatuur.begin()
        #expect(apparatuur.trainer == nil)
        #expect(apparatuur.hartslagmeter == nil)
    }

    /// Begint pas als de trainer heeft gemeld dat er wordt getrapt.
    private func startTrappend(_ rijder: Rijder, _ radio: Proefradio) async throws {
        rijder.apparatuur.begin()
        try await wachtTot { rijder.apparatuur.toestand == .verbonden }
        radio.meldFietsdata(op: .zero)
        let trainer = try #require(rijder.apparatuur.trainer)
        while (try? await trainer.meet().cadans) != 88 { try await Task.sleep(for: .milliseconds(5)) }
        rijder.start(lang)
    }

    @Test func deRitGebruiktTrainerEnInstellingen() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(ftp: 390, schakelstap: 10, hoogsteDoel: 205, trainer: kickr))
        let radio = Proefradio()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(opslag: opslag, radio: radio), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord())
        try await startTrappend(rijder, radio)
        // De training vraagt 200 W bij deze FTP, en meer dan 205 W mag niet.
        try await wachtTot { radio.doelen == [200] }
        radio.meldFietsdata(op: .seconds(60))
        try await wachtTot { rijder.beeld?.waardes.gemeten == 200 }
        rijder.zwaarder()
        try await wachtTot { radio.doelen == [200, 205] }
        rijder.stop()
        try await wachtTot { radio.doelen == [200, 205, 50] }
    }

    @Test func eenGekozenTrainerDieErNietIsGeeftGeenNagebootsteRit() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(trainer: kickr))
        let radio = Proefradio()
        radio.valWeg()
        var limieten = FtmsTrainer.Limieten()
        limieten.aansluiten = .milliseconds(100)
        let rijder = Rijder(
            map: leeg, apparatuur: proefapparatuur(opslag: opslag, limieten: limieten, radio: radio), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord())
        rijder.apparatuur.begin()
        rijder.start(lang)
        try await wachtTot { !rijder.isBezig }
        #expect(rijder.melding == "De trainer is niet te vinden.")
        #expect(!rijder.venster.isZichtbaar)
    }

    @Test func pauzeTijdensHetWachtenBegintDeRitInPauze() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(trainer: kickr))
        let radio = Proefradio()
        radio.valWeg()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(opslag: opslag, radio: radio), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord())
        rijder.apparatuur.begin()
        rijder.start(lang)
        #expect(!rijder.isZelfGepauzeerd)
        rijder.pauzeOfVerder()
        #expect(rijder.isZelfGepauzeerd)
        try await Task.sleep(for: .milliseconds(50))
        radio.komTerug()
        try await wachtTot { rijder.beeld != nil }
        #expect(rijder.isZelfGepauzeerd)
        try await wachtTot { radio.doelen == [50] }
        rijder.pauzeOfVerder()
        radio.meldFietsdata(op: .zero)
        // Daarna gaat het doel geleidelijk terug naar het blok.
        try await wachtTot { radio.doelen.count > 2 }
        #expect(radio.doelen.allSatisfy { (50...100).contains($0) })
        rijder.stop()
    }

    // MARK: Afsluiten

    @Test func commandQStuurtEerstHetRustdoel() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(trainer: kickr))
        let radio = Proefradio()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(opslag: opslag, radio: radio), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord())
        try await startTrappend(rijder, radio)
        try await wachtTot { radio.doelen == [100] }

        var doelenBijSluiten: [[Int]] = []
        let regelaar = Appregelaar(rijder: rijder, ontwerpen: geenOntwerpen(), vraagOpnieuw: vraagtNiets) { doelenBijSluiten.append(radio.doelen) }
        #expect(regelaar.applicationShouldTerminate(NSApplication.shared) == .terminateLater)
        #expect(regelaar.applicationShouldTerminate(NSApplication.shared) == .terminateLater)
        try await wachtTot { !doelenBijSluiten.isEmpty }
        #expect(doelenBijSluiten == [[100, 50]])
        rijder.start(lang)
        #expect(!rijder.isBezig)
    }

    /// Een rit op een radio die net is weggevallen.
    private func ritZonderTrainer() async throws -> (Rijder, Proefradio) {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(trainer: kickr))
        let radio = Proefradio()
        let rijder = Rijder(
            map: leeg, apparatuur: proefapparatuur(opslag: opslag, radio: radio), ritmap: proefritmap(),
            toetsenbord: Proeftoetsenbord())
        try await startTrappend(rijder, radio)
        try await wachtTot { radio.doelen == [100] }
        radio.valWeg()
        try await wachtTot { rijder.beeld?.pauze == .trainerWeg }
        return (rijder, radio)
    }

    @Test func stopTijdensHetVerbindenGeeftDaarnaAlsnogHetRustdoel() async throws {
        let (rijder, radio) = try await ritZonderTrainer()
        try teken(
            Hoofdvenster(rijder: rijder, ontwerpen: geenOntwerpen()),
            maat: NSSize(width: 760, height: 480), als: "hoofdvenster-trainer-weg")
        rijder.stop()
        #expect(!rijder.isBezig)
        radio.komTerug()
        try await wachtTot { radio.doelen == [100, 50] }
    }

    @Test func commandQTijdensHetVerbindenWachtOpDeTrainer() async throws {
        let (rijder, radio) = try await ritZonderTrainer()
        var doelenBijSluiten: [[Int]] = []
        let regelaar = Appregelaar(rijder: rijder, ontwerpen: geenOntwerpen(), vraagOpnieuw: vraagtNiets) {
            doelenBijSluiten.append(radio.doelen)
        }
        _ = regelaar.applicationShouldTerminate(NSApplication.shared)
        try await Task.sleep(for: .milliseconds(100))
        #expect(doelenBijSluiten.isEmpty)
        radio.komTerug()
        try await wachtTot { !doelenBijSluiten.isEmpty }
        #expect(doelenBijSluiten == [[100, 50]])
    }

    @Test func eenTrainerDieNietTerugkomtHoudtHetSluitenNietTegen() async throws {
        let (rijder, _) = try await ritZonderTrainer()
        var gesloten = false
        let regelaar = Appregelaar(
            rijder: rijder, ontwerpen: geenOntwerpen(), wachttijd: .milliseconds(100), vraagOpnieuw: vraagtNiets
        ) { gesloten = true }
        _ = regelaar.applicationShouldTerminate(NSApplication.shared)
        try await wachtTot { gesloten }
    }

    @Test func eenZwijgendeTrainerHoudtHetSluitenNietTegen() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(trainer: kickr))
        let radio = Proefradio()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(opslag: opslag, radio: radio), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord())
        try await startTrappend(rijder, radio)
        try await wachtTot { radio.doelen == [100] }
        radio.gedraagJe(.zwijgt)
        var gesloten = false
        let regelaar = Appregelaar(rijder: rijder, ontwerpen: geenOntwerpen(), wachttijd: .milliseconds(100), vraagOpnieuw: vraagtNiets) { gesloten = true }
        _ = regelaar.applicationShouldTerminate(NSApplication.shared)
        try await wachtTot { gesloten }
    }

    // MARK: Uiterlijk

    @Test func afbeeldingenVanDeVensters() async throws {
        let maat = NSSize(width: 500, height: 720)
        let zonder = proefapparatuur()
        try teken(
            Instellingenvenster(rijder: Rijder(map: leeg, apparatuur: zonder, ritmap: proefritmap(), toetsenbord: Proeftoetsenbord())), maat: maat,
            als: "instellingen-geen-trainer")

        let ander = GevondenApparaat(id: UUID(), naam: "KICKR CORE 5678")
        let met = proefapparatuur(zoeker: Proefzoeker(berichten: [.gevonden(kickr), .gevonden(ander)]))
        let rijder = Rijder(map: leeg, apparatuur: met, ritmap: proefritmap(), toetsenbord: Proeftoetsenbord())
        met.kies(kickr)
        met.trainers.zoek()
        try await wachtTot { met.toestand == .verbonden && met.trainers.gevonden.count == 2 }
        try teken(
            Instellingenvenster(rijder: rijder), maat: maat, als: "instellingen")
        met.stopMetZoeken()
        try teken(
            Hoofdvenster(rijder: rijder, ontwerpen: geenOntwerpen(), gekozen: .test), maat: NSSize(width: 760, height: 480),
            als: "hoofdvenster-trainertest")
    }
}
