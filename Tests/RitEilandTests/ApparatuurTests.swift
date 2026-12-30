import AppKit
import Proefradio
import RitEilandKern
import SwiftUI
import Testing

@testable import RitEiland

struct Proefzoeker: Trainerzoeker {
    var berichten: [Zoekbericht] = []
    func zoek() -> AsyncStream<Zoekbericht> {
        // Blijft open, net als echt zoeken.
        AsyncStream { uitvoer in berichten.forEach { uitvoer.yield($0) } }
    }
}

/// Eigen plek voor de instellingen en nooit echte Bluetooth.
@MainActor
func proefapparatuur(
    opslag: Instellingenopslag? = nil, zoeker: Proefzoeker = Proefzoeker(),
    limieten: FtmsTrainer.Limieten = .init(), zoektijd: Duration = .seconds(30),
    radio: Proefradio = Proefradio()
) -> Apparatuur {
    Apparatuur(
        opslag: opslag ?? proefopslag(), zoeker: zoeker, maakRadio: { _ in radio },
        limieten: limieten, zoektijd: zoektijd)
}

/// Bewaart alleen in het geheugen.
func proefopslag() -> Instellingenopslag { Instellingenopslag(Geheugenplek()) }

private final class Geheugenplek: UserDefaults {
    private var waardes: [String: Any] = [:]
    override func data(forKey naam: String) -> Data? { waardes[naam] as? Data }
    override func set(_ waarde: Any?, forKey naam: String) { waardes[naam] = waarde }
}

let kickr = GevondenTrainer(id: UUID(), naam: "KICKR CORE 1234")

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
                .gevonden(GevondenTrainer(id: kickr.id, naam: "Naamloos apparaat")),
                .gevonden(kickr),
            ]), radio: radio)
        apparatuur.zoek()
        try await wachtTot { apparatuur.gevonden == [kickr] }
        #expect(apparatuur.zoekt)

        apparatuur.kies(kickr)
        #expect(!apparatuur.zoekt)
        try await wachtTot { apparatuur.toestand == .verbonden }
        #expect(opslag.lees().trainer == kickr)

        apparatuur.vergeetTrainer()
        #expect(apparatuur.toestand == .los)
        #expect(opslag.lees().trainer == nil)
        try await wachtTot { !radio.isAangesloten }
    }

    @Test func zoekenStoptVanzelf() async throws {
        let apparatuur = proefapparatuur(zoektijd: .milliseconds(50))
        apparatuur.zoek()
        #expect(apparatuur.zoekt)
        try await wachtTot { !apparatuur.zoekt }
    }

    @Test func eenZoekfoutIsTeZien() async throws {
        let apparatuur = proefapparatuur(
            zoeker: Proefzoeker(berichten: [.mislukt(.bluetoothUit)]))
        apparatuur.zoek()
        try await wachtTot { apparatuur.zoekfout == .bluetoothUit }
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
            })
        apparatuur.begin()
        #expect(apparatuur.trainer == nil)
    }

    @Test func deRitGebruiktTrainerEnInstellingen() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(ftp: 390, schakelstap: 10, hoogsteDoel: 205, trainer: kickr))
        let radio = Proefradio()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(opslag: opslag, radio: radio))
        rijder.apparatuur.begin()
        rijder.start(lang)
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
            map: leeg, apparatuur: proefapparatuur(opslag: opslag, limieten: limieten, radio: radio))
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
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(opslag: opslag, radio: radio))
        rijder.apparatuur.begin()
        rijder.start(lang)
        #expect(!rijder.isPauze)
        rijder.pauzeOfVerder()
        #expect(rijder.isPauze)
        try await Task.sleep(for: .milliseconds(50))
        radio.komTerug()
        try await wachtTot { rijder.beeld != nil }
        #expect(rijder.isPauze)
        try await wachtTot { radio.doelen == [50] }
        rijder.pauzeOfVerder()
        try await wachtTot { radio.doelen == [50, 100] }
        rijder.stop()
    }

    // MARK: Afsluiten

    @Test func commandQStuurtEerstHetRustdoel() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(trainer: kickr))
        let radio = Proefradio()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(opslag: opslag, radio: radio))
        rijder.apparatuur.begin()
        rijder.start(lang)
        try await wachtTot { radio.doelen == [100] }

        var doelenBijSluiten: [[Int]] = []
        let regelaar = Appregelaar(rijder: rijder) { doelenBijSluiten.append(radio.doelen) }
        #expect(regelaar.applicationShouldTerminate(NSApplication.shared) == .terminateLater)
        #expect(regelaar.applicationShouldTerminate(NSApplication.shared) == .terminateLater)
        try await wachtTot { !doelenBijSluiten.isEmpty }
        #expect(doelenBijSluiten == [[100, 50]])
        rijder.start(lang)
        #expect(!rijder.isBezig)
    }

    @Test func eenZwijgendeTrainerHoudtHetSluitenNietTegen() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(trainer: kickr))
        let radio = Proefradio()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(opslag: opslag, radio: radio))
        rijder.apparatuur.begin()
        rijder.start(lang)
        try await wachtTot { radio.doelen == [100] }
        radio.gedraagJe(.zwijgt)
        var gesloten = false
        let regelaar = Appregelaar(rijder: rijder, wachttijd: .milliseconds(100)) { gesloten = true }
        _ = regelaar.applicationShouldTerminate(NSApplication.shared)
        try await wachtTot { gesloten }
    }

    // MARK: Uiterlijk

    /// Tekent een venster zonder het te tonen, en bewaart het in `uitvoer/`.
    private func teken(_ inhoud: some View, maat: NSSize, als naam: String) throws {
        _ = NSApplication.shared
        let venster = NSWindow(
            contentRect: NSRect(origin: .zero, size: maat), styleMask: [.titled],
            backing: .buffered, defer: false)
        venster.isReleasedWhenClosed = false
        let vlak = NSHostingView(
            rootView: inhoud.background(Color(nsColor: .windowBackgroundColor)))
        venster.contentView = vlak
        vlak.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: .now.addingTimeInterval(0.2))
        let beeld = try #require(vlak.bitmapImageRepForCachingDisplay(in: vlak.bounds))
        vlak.cacheDisplay(in: vlak.bounds, to: beeld)
        // Meer dan één kleur: er staat echt iets.
        var kleuren: Set<String> = []
        for x in stride(from: 0, to: beeld.pixelsWide, by: 7) {
            for y in stride(from: 0, to: beeld.pixelsHigh, by: 7) {
                kleuren.insert("\(beeld.colorAt(x: x, y: y) as Any)")
            }
        }
        #expect(kleuren.count > 5)
        let map = URL(filePath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appending(path: "uitvoer")
        try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
        try #require(beeld.representation(using: .png, properties: [:]))
            .write(to: map.appending(path: "\(naam).png"))
    }

    @Test func afbeeldingenVanDeVensters() async throws {
        let maat = NSSize(width: 500, height: 430)
        let zonder = proefapparatuur()
        try teken(
            Instellingenvenster(apparatuur: zonder, isBezig: false), maat: maat,
            als: "instellingen-geen-trainer")

        let ander = GevondenTrainer(id: UUID(), naam: "KICKR CORE 5678")
        let met = proefapparatuur(zoeker: Proefzoeker(berichten: [.gevonden(kickr), .gevonden(ander)]))
        met.kies(kickr)
        met.zoek()
        try await wachtTot { met.toestand == .verbonden && met.gevonden.count == 2 }
        try teken(
            Instellingenvenster(apparatuur: met, isBezig: false), maat: maat, als: "instellingen")
        met.stopMetZoeken()

        let rijder = Rijder(map: leeg, apparatuur: met)
        try teken(
            Hoofdvenster(rijder: rijder, gekozen: 0), maat: NSSize(width: 760, height: 480),
            als: "hoofdvenster-trainertest")
    }
}
