import Foundation
import RitEilandKern
import Testing

@testable import RitEiland

/// Traag, zoals Bluetooth. Onthoudt elk doel dat binnenkomt.
private actor TrageTrainer: Trainer {
    private let trainer = NagebootsteTrainer()
    private(set) var doelen: [Int] = []

    var isVerbonden: Bool { get async { await trainer.isVerbonden } }
    var sessie: Int { get async { await trainer.sessie } }
    func verbind() async throws(Trainerfout) { try await trainer.verbind() }
    func stelDoelIn(_ doel: Doelvermogen) async throws(Trainerfout) {
        try await trainer.stelDoelIn(doel)
        doelen.append(doel.watt)
    }
    func stelDoelInZodraVerbonden(_ doel: Doelvermogen) async {
        await trainer.stelDoelInZodraVerbonden(doel)
    }
    func meet() async throws(Trainerfout) -> Meting {
        // Ook na annuleren echt wachten, want een antwoord is dan al onderweg.
        await Task.detached { try? await Task.sleep(for: .milliseconds(300)) }.value
        return try await trainer.meet()
    }
}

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
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord())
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
    }

    @Test func deKnoppenInHetEilandBedienenDeRit() async throws {
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord())
        rijder.start(lang)
        rijder.acties.zwaarder()
        try await wacht { rijder.beeld?.waardes.verschil == 5 }
        rijder.acties.lichter()
        rijder.acties.lichter()
        try await wacht { rijder.beeld?.waardes.verschil == -5 }
        rijder.acties.pauzeOfVerder()
        try await wacht { rijder.beeld?.isPauze == true }
        rijder.acties.stop()
        #expect(!rijder.isBezig)
    }

    /// Wacht tot de trainer dit doel als laatste kreeg.
    private func wacht(op doel: Int, bij trainer: TrageTrainer) async throws {
        for _ in 0..<500 {
            if await trainer.doelen.last == doel { return }
            try await Task.sleep(for: .milliseconds(20))
        }
        Issue.record("doel \(doel) kwam niet binnen")
    }

    @Test func eenLaatBeeldNaStopZetHetEilandNietTerug() async throws {
        let trainer = TrageTrainer()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord(), maakTrainer: { trainer })
        rijder.start(lang)
        // De eerste meting is nu onderweg.
        try await wacht(op: 100, bij: trainer)
        rijder.stop()
        // Het rustdoel komt pas na het late beeld.
        try await wacht(op: 50, bij: trainer)
        #expect(rijder.beeld == nil)
        #expect(!rijder.venster.isZichtbaar)
    }

    @Test func eenGestopteRitStoortDeVolgendeNiet() async throws {
        let trainer = TrageTrainer()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord(), maakTrainer: { trainer })
        let andere = Training(naam: "Andere", blokken: [Blok(duur: .seconds(600), deelVanFTP: 1)])
        rijder.start(lang)
        try await wacht(op: 100, bij: trainer)
        rijder.stop()
        rijder.start(andere)
        try await wacht { rijder.beeld != nil }
        // Het eerste beeld is van de nieuwe rit, en het rustdoel kwam ervoor.
        #expect(rijder.beeld?.waardes.doel == 195)
        #expect(await trainer.doelen == [100, 50, 195])
        #expect(rijder.training == andere)
        #expect(rijder.venster.isZichtbaar)
        rijder.stop()
    }

    @Test func naHetEindBlijftHetEilandNogEvenStaan() async throws {
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord(), nabeeld: .seconds(2))
        rijder.start(Training(naam: "Kort", blokken: [Blok(duur: .seconds(1), deelVanFTP: 0.5)]))
        try await wacht { rijder.beeld?.stand.isKlaar == true }
        #expect(rijder.venster.isZichtbaar)
        #expect(rijder.beeld?.waardes.isKlaar == true)
        try await wacht { !rijder.isBezig }
        #expect(!rijder.venster.isZichtbaar)
        #expect(rijder.melding == "Klaar: Kort")
    }

    @Test func zonderTrainerKomtErEenMelding() async throws {
        let trainer = NagebootsteTrainer()
        await trainer.valWeg()
        let rijder = Rijder(map: leeg, apparatuur: proefapparatuur(), ritmap: proefritmap(), toetsenbord: Proeftoetsenbord(), maakTrainer: { trainer })
        rijder.start(lang)
        try await wacht { !rijder.isBezig }
        #expect(rijder.melding == "De trainer is niet te vinden.")
        #expect(!rijder.venster.isZichtbaar)
    }
}
