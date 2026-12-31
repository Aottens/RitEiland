import AppKit
import RitEilandKern
import Sneltoetsen
import Testing

@testable import RitEiland

@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct SchakelenTests {
    private let leeg = Trainingenmap(URL(filePath: "/bestaat-niet"))
    private let lang = Training(
        naam: "Lang", blokken: [Blok(duur: .seconds(600), deelVanFTP: 100.0 / 195)])

    private func maak(_ toetsenbord: Proeftoetsenbord, nabeeld: Duration = .zero) -> Rijder {
        Rijder(
            map: leeg, apparatuur: proefapparatuur(), ritmap: proefritmap(), toetsenbord: toetsenbord, nabeeld: nabeeld)
    }

    /// Wat stap 5 vraagt, op de nagebootste trainer.
    @Test func tweeKeerDeSneltoetsZwaarderGeeft10WattErbijEnHetVermogenVolgt() async throws {
        let toetsenbord = Proeftoetsenbord()
        let rijder = maak(toetsenbord)
        rijder.start(lang)
        try await wachtTot { rijder.beeld?.waardes.gemeten == 100 }

        toetsenbord.druk(.zwaarder)
        toetsenbord.druk(.zwaarder)
        try await wachtTot { rijder.beeld?.waardes.doel == 110 }
        #expect(rijder.beeld?.waardes.verschilTekst == "+10 W")
        try await wachtTot { rijder.beeld?.waardes.gemeten == 110 }

        toetsenbord.druk(.lichter)
        try await wachtTot { rijder.beeld?.waardes.gemeten == 105 }

        rijder.acties.naarNul()
        try await wachtTot { rijder.beeld?.waardes.gemeten == 100 }
        #expect(rijder.beeld?.waardes.verschilTekst == nil)
        rijder.stop()
    }

    @Test func eenNieuweRitBegintWeerOp0() async throws {
        let toetsenbord = Proeftoetsenbord()
        let rijder = maak(toetsenbord)
        rijder.start(lang)
        toetsenbord.druk(.zwaarder)
        try await wachtTot { rijder.beeld?.waardes.verschil == 5 }
        rijder.stop()
        rijder.start(lang)
        try await wachtTot { rijder.beeld != nil }
        #expect(rijder.beeld?.waardes.verschil == 0)
        rijder.stop()
    }

    @Test func deToetsenLiggenAlleenTijdensEenRitVast() async throws {
        let toetsenbord = Proeftoetsenbord()
        let rijder = maak(toetsenbord)
        #expect(toetsenbord.vastgelegd.isEmpty)
        rijder.start(lang)
        #expect(toetsenbord.vastgelegd == [.zwaarder, .lichter])
        rijder.stop()
        #expect(toetsenbord.vastgelegd.isEmpty)
    }

    @Test func naDeLaatsteSecondeKomenDeToetsenMeteenVrij() async throws {
        let toetsenbord = Proeftoetsenbord()
        let rijder = maak(toetsenbord, nabeeld: .seconds(30))
        rijder.start(Training(naam: "Kort", blokken: [Blok(duur: .seconds(1), deelVanFTP: 0.5)]))
        try await wachtTot { rijder.beeld?.stand.isKlaar == true }
        #expect(rijder.isBezig)
        #expect(toetsenbord.vastgelegd.isEmpty)
        rijder.stop()
    }

    @Test func alsDeRitNietBegintKomenDeToetsenOokVrij() async throws {
        let toetsenbord = Proeftoetsenbord()
        let trainer = NagebootsteTrainer()
        await trainer.valWeg()
        let rijder = Rijder(
            map: leeg, apparatuur: proefapparatuur(), ritmap: proefritmap(), toetsenbord: toetsenbord,
            maakTrainer: { trainer })
        rijder.start(lang)
        try await wachtTot { !rijder.isBezig }
        #expect(toetsenbord.vastgelegd.isEmpty)
    }

    @Test func eenBezetteToetsIsTeZienEnDeAndereWerkt() async throws {
        let toetsenbord = Proeftoetsenbord(bezet: [.zwaarder])
        let rijder = maak(toetsenbord)
        rijder.start(lang)
        #expect(rijder.bezetteToetsen == [.zwaarder])
        toetsenbord.druk(.lichter)
        try await wachtTot { rijder.beeld?.waardes.verschil == -5 }
        let maat = NSSize(width: 760, height: 480)
        try teken(
            Hoofdvenster(rijder: rijder, ontwerpen: geenOntwerpen()), maat: maat,
            als: "hoofdvenster-toets-bezet")
        rijder.stop()
        #expect(rijder.bezetteToetsen.isEmpty)

        let vrij = maak(Proeftoetsenbord())
        vrij.start(lang)
        try await wachtTot { vrij.beeld != nil }
        try teken(
            Hoofdvenster(rijder: vrij, ontwerpen: geenOntwerpen()), maat: maat,
            als: "hoofdvenster-rit")
        vrij.stop()
    }
}
