import Foundation
import RitEilandKern
import Testing

@testable import RitEiland

@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct RijderTests {
    private let leeg = Trainingenmap(URL(filePath: "/bestaat-niet"))
    private let lang = Training(
        naam: "Lang", blokken: [Blok(duur: .seconds(600), deelVanFTP: 100.0 / 195)])

    /// Wacht hoogstens 10 seconden.
    private func wacht(tot klopt: () -> Bool) async throws {
        for _ in 0..<500 where !klopt() { try await Task.sleep(for: .milliseconds(20)) }
        #expect(klopt())
    }

    @Test func startPauzeVerderEnStop() async throws {
        let rijder = Rijder(map: leeg)
        rijder.start(lang)
        try await wacht { rijder.venster.isZichtbaar }
        #expect(rijder.training == lang)
        #expect(rijder.beeld?.waardes.doel == 100)

        rijder.pauzeOfVerder()
        try await wacht { rijder.beeld?.isPauze == true }
        rijder.pauzeOfVerder()
        try await wacht { rijder.beeld?.isPauze == false }

        rijder.stop()
        #expect(!rijder.isBezig)
        #expect(!rijder.venster.isZichtbaar)
        // Een laat beeld van de gestopte rit zet het eiland niet terug.
        try await Task.sleep(for: .milliseconds(600))
        #expect(!rijder.venster.isZichtbaar)
    }

    @Test func eenGestopteRitStoortDeVolgendeNiet() async throws {
        let rijder = Rijder(map: leeg)
        let andere = Training(naam: "Andere", blokken: [Blok(duur: .seconds(600), deelVanFTP: 1)])
        rijder.start(lang)
        try await wacht { rijder.beeld != nil }
        rijder.stop()
        rijder.start(andere)
        try await Task.sleep(for: .milliseconds(600))
        #expect(rijder.training == andere)
        #expect(rijder.beeld?.waardes.doel == 195)
        #expect(rijder.venster.isZichtbaar)
        rijder.stop()
    }

    @Test func naHetEindBlijftHetEilandNogEvenStaan() async throws {
        let rijder = Rijder(map: leeg)
        rijder.start(Training(naam: "Kort", blokken: [Blok(duur: .seconds(1), deelVanFTP: 0.5)]))
        try await wacht { rijder.beeld?.stand.isKlaar == true }
        #expect(rijder.venster.isZichtbaar)
        #expect(rijder.beeld?.waardes.isKlaar == true)
        rijder.stop()
        #expect(!rijder.venster.isZichtbaar)
    }

    @Test func zonderTrainerKomtErEenMelding() async throws {
        let trainer = NagebootsteTrainer()
        await trainer.valWeg()
        let rijder = Rijder(map: leeg, maakTrainer: { trainer })
        rijder.start(lang)
        try await wacht { !rijder.isBezig }
        #expect(rijder.melding == "De trainer is niet te vinden.")
        #expect(!rijder.venster.isZichtbaar)
    }
}
