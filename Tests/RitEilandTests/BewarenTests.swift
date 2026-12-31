import AppKit
import RitEilandKern
import Testing

@testable import RitEiland

/// Een eigen tijdelijke map, nooit die van de eigenaar.
func proefritmap() -> Ritmap {
    let plek = FileManager.default.temporaryDirectory
        .appending(path: "RitEilandTests-\(UUID().uuidString)")
    return Ritmap(plek: plek.appending(path: "Fietsritten"), logplek: plek.appending(path: "log")) {
        _ in true
    }
}

/// Voor `Appregelaar` in tests: het echte venster zou de test laten hangen.
@MainActor
func vraagtNiets(_ fout: String) -> Bool {
    Issue.record("de app vroeg iets bij het afsluiten: \(fout)")
    return false
}

@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct BewarenTests {
    private let leeg = Trainingenmap(URL(filePath: "/bestaat-niet"))
    private let lang = Training(
        naam: "Lang", blokken: [Blok(duur: .seconds(600), vermogen: .watt(100))])
    private let maat = NSSize(width: 760, height: 480)

    private func rijder(_ map: Ritmap) -> Rijder {
        Rijder(
            map: leeg, apparatuur: proefapparatuur(), ritmap: map, toetsenbord: Proeftoetsenbord(),
            nabeeld: .seconds(30))
    }

    private func bestanden(_ plek: URL) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: plek.path)) ?? []
    }

    private func ritDieIsAfgebroken(_ map: Ritmap) throws {
        try FileManager.default.createDirectory(at: map.logplek, withIntermediateDirectories: true)
        let regels = (0...5).map {
            #"{"ms":\#($0)000,"gereden":\#($0)000,"loopt":true,"vermogen":100,"cadans":90}"#
        }
        let kop =
            #"{"versie":1,"naam":"Lang","begin":1798744500,"tijdzone":3600,"isNagebootst":false}"#
        try Data(([kop] + regels).joined(separator: "\n").utf8)
            .write(to: map.logplek.appending(path: "a.ritlog"))
    }

    @Test func naCommandQStaatDeRitErEnNaEenCrashOok() async throws {
        let map = proefritmap()
        let rijder = rijder(map)
        rijder.start(lang)
        try await wachtTot {
            (rijder.beeld?.stand.resterendInRit).map { $0 < .seconds(598.8) } ?? false
        }
        // Terwijl de rit loopt, staat hij al op schijf.
        #expect(bestanden(map.logplek).count == 1)
        #expect(bestanden(map.plek).isEmpty)
        var gesloten = false
        let regelaar = Appregelaar(
            rijder: rijder, ontwerpen: geenOntwerpen(), vraagOpnieuw: vraagtNiets
        ) { gesloten = true }
        _ = regelaar.applicationShouldTerminate(NSApplication.shared)
        try await wachtTot { gesloten }
        // Zonder gekozen trainer is het een nagebootste rit.
        let rit = try #require(rijder.bewaard)
        #expect(rit.isNagebootst)
        #expect(bestanden(map.plek) == [rit.plek.lastPathComponent])
        #expect(bestanden(map.logplek).isEmpty)

        try ritDieIsAfgebroken(map)
        let volgende = Rijder(
            map: Trainingenmap(
                URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                    .deletingLastPathComponent().appending(path: "trainingen")),
            apparatuur: proefapparatuur(), ritmap: map, toetsenbord: Proeftoetsenbord())
        volgende.herstelRitten()
        try await wachtTot { volgende.bewaard != nil }
        #expect(volgende.bewaard?.isNagebootst == false)
        #expect(volgende.melding == "Een afgebroken rit is alsnog bewaard.")
        #expect(bestanden(map.plek).count == 2)
        try teken(
            Hoofdvenster(rijder: volgende, ontwerpen: geenOntwerpen()), maat: maat,
            als: "hoofdvenster-hersteld")
    }

    /// Niet pas als het eiland na 30 seconden verdwijnt.
    @Test func naDeLaatsteSecondeStaatDeRitErMeteen() async throws {
        let rijder = rijder(proefritmap())
        rijder.start(Training(naam: "Kort", blokken: [Blok(duur: .seconds(1), vermogen: .watt(100))]))
        try await wachtTot { rijder.bewaard != nil }
        #expect(rijder.isBezig)
        try teken(
            Hoofdvenster(rijder: rijder, ontwerpen: geenOntwerpen()), maat: maat,
            als: "hoofdvenster-bewaard")
        rijder.stop()
    }

    @Test func mislukkenGeeftEenMeldingEnDeRitLooptDoor() async throws {
        let map = proefritmap()
        // Op de plek van beide mappen staat al een bestand.
        try FileManager.default.createDirectory(
            at: map.plek.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: map.plek)
        try Data().write(to: map.logplek)
        let rijder = rijder(map)
        rijder.start(lang)
        try await wachtTot { rijder.logfout != nil }
        #expect(rijder.logfout?.hasPrefix("De rit komt nu niet op schijf") == true)
        try await wachtTot {
            (rijder.beeld?.stand.resterendInRit).map { $0 < .seconds(598.8) } ?? false
        }
        try teken(
            Hoofdvenster(rijder: rijder, ontwerpen: geenOntwerpen()), maat: maat,
            als: "hoofdvenster-niet-bewaard")
        rijder.stop()
        try await wachtTot { rijder.bewaarfout?.hasPrefix("De rit is niet als .fit bewaard") == true }
        #expect(rijder.bewaard == nil)
        #expect(rijder.logfout == nil)
        // Ook het logboek is mislukt, dus de rit staat alleen nog in het geheugen.
        #expect(rijder.bewaarfout?.contains("Laat RitEiland open") == true)
        try teken(
            Hoofdvenster(rijder: rijder, ontwerpen: geenOntwerpen(), gekozen: .test), maat: maat,
            als: "hoofdvenster-fit-mislukt")

        // Sluiten gaat niet stilletjes: de app vraagt het eerst, en na ruimte maken lukt het.
        var vragen: [String] = []
        var gesloten = false
        let regelaar = Appregelaar(
            rijder: rijder, ontwerpen: geenOntwerpen(),
            vraagOpnieuw: { fout in
                vragen.append(fout)
                if vragen.count == 2 { try? FileManager.default.removeItem(at: map.plek) }
                return true
            }
        ) { gesloten = true }
        _ = regelaar.applicationShouldTerminate(NSApplication.shared)
        try await wachtTot { gesloten }
        #expect(vragen.count == 2)
        #expect(vragen.first?.contains("Laat RitEiland open") == true)
        #expect(rijder.bewaard != nil)
        #expect(rijder.bewaarfout == nil)
        #expect(bestanden(map.plek).count == 1)
    }

    /// Een gestopte rit van ruim een seconde waarvan de .fit niet lukte.
    private func ritZonderFit(_ map: Ritmap, ookGeenLogboek: Bool) async throws -> Rijder {
        try FileManager.default.createDirectory(
            at: map.plek.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: map.plek)
        if ookGeenLogboek { try Data().write(to: map.logplek) }
        let rijder = rijder(map)
        rijder.start(lang)
        try await wachtTot {
            (rijder.beeld?.stand.resterendInRit).map { $0 < .seconds(598.8) } ?? false
        }
        rijder.stop()
        try await wachtTot { rijder.bewaarfout != nil }
        #expect(rijder.isAlleenInGeheugen == ookGeenLogboek)
        return rijder
    }

    private func sluit(_ rijder: Rijder) async throws {
        var gesloten = false
        let regelaar = Appregelaar(
            rijder: rijder, ontwerpen: geenOntwerpen(), vraagOpnieuw: vraagtNiets
        ) { gesloten = true }
        _ = regelaar.applicationShouldTerminate(NSApplication.shared)
        try await wachtTot { gesloten }
    }

    @Test func metEenCompleetLogboekSluitDeAppZonderVraag() async throws {
        let map = proefritmap()
        let rijder = try await ritZonderFit(map, ookGeenLogboek: false)
        try await sluit(rijder)
        #expect(rijder.bewaard == nil)
        // De volgende start maakt hier de .fit van.
        #expect(bestanden(map.logplek).count == 1)
    }

    @Test func isErWeerRuimteDanBewaartAfsluitenDeRitZonderVraag() async throws {
        let map = proefritmap()
        let rijder = try await ritZonderFit(map, ookGeenLogboek: true)
        try FileManager.default.removeItem(at: map.plek)
        try await sluit(rijder)
        #expect(rijder.bewaard != nil)
        #expect(bestanden(map.plek).count == 1)
    }

    @Test func zonderGeredenSecondeZegtDeAppDat() async throws {
        let map = proefritmap()
        let trainer = NagebootsteTrainer()
        await trainer.stopMetTrappen()
        let rijder = Rijder(
            map: leeg, apparatuur: proefapparatuur(), ritmap: map, toetsenbord: Proeftoetsenbord(),
            maakTrainer: { trainer })
        rijder.start(lang)
        try await wachtTot { rijder.beeld != nil }
        rijder.stop()
        try await wachtTot { rijder.melding != nil }
        #expect(rijder.melding == "Niets bewaard: er is geen seconde gereden.")
        #expect(bestanden(map.plek).isEmpty)
    }
}
