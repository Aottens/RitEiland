import Foundation
import RitEilandKern
import Testing

private actor Doelen: Trainer {
    private let trainer: NagebootsteTrainer
    private(set) var alle: [Int] = []
    init(_ trainer: NagebootsteTrainer) { self.trainer = trainer }

    var isVerbonden: Bool { get async { await trainer.isVerbonden } }
    var sessie: Int { get async { await trainer.sessie } }
    func verbind() async throws(Trainerfout) { try await trainer.verbind() }
    func stelDoelIn(_ doel: Doelvermogen) async throws(Trainerfout) {
        try await trainer.stelDoelIn(doel)
        alle.append(doel.watt)
    }
    func stelDoelInZodraVerbonden(_ doel: Doelvermogen) {}
    func meet() async throws(Trainerfout) -> Meting { try await trainer.meet() }
}

@Suite struct OntwerpTests {
    private let voorbeeld = Ontwerp(
        naam: " Mijn: training/1 ",
        onderdelen: [
            .los(Bouwblok(seconden: 60, vermogen: 100, eindvermogen: 110, eenheid: .watt)),
            .herhaling(
                3,
                [
                    Bouwblok(seconden: 120, vermogen: 90, eenheid: .procent),
                    Bouwblok(seconden: 60, vermogen: 100, eenheid: .watt),
                ]),
            .los(Bouwblok(seconden: 10, vermogen: 900, eenheid: .watt)),
        ])

    private func metMap(_ proef: (Ontwerpmap) async throws -> Void) async throws {
        let plek = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: plek) }
        try await proef(
            Ontwerpmap(
                plek.appending(path: "nog/niet"),
                gooiWeg: { try FileManager.default.removeItem(at: $0) }))
    }

    /// Maken, bewaren, opnieuw openen en helemaal rijden.
    @Test(arguments: [(195, 176), (250, 225)])
    func bewaardeTrainingLooptHelemaalDoor(ftp: Int, negentigProcent: Int) async throws {
        try await metMap { map in
            let bestand = try map.bewaar(voorbeeld)
            let bewaard = try #require(Ontwerpmap(map.plek).lees().bewaard.first)
            #expect(bewaard.bestand == bestand)
            #expect(bewaard.ontwerp.naam == "Mijn: training/1")
            let training = bewaard.ontwerp.training
            #expect(training.blokken == voorbeeld.training.blokken)
            #expect(training.duur == .seconds(610))

            let klok = Sprongklok()
            let trainer = Doelen(NagebootsteTrainer(tijd: { klok.sindsBegin }))
            try await Ritspeler(rit: Rit(training: training, ftp: ftp), trainer: trainer, klok: klok)
                .speel { _ in }
            #expect(klok.sindsBegin == .seconds(610))
            // De opbouw gaat per watt. Het percentage volgt de FTP, vaste watts
            // niet. 900 W gaat nooit boven het maximum van 600 W.
            #expect(
                await trainer.alle == Array(100...110)
                    + [negentigProcent, 100, negentigProcent, 100, negentigProcent, 100, 600, 50])
        }
    }

    @Test func afbouwEnSchakelen() {
        let begin = ContinuousClock().now
        var rit = Rit<ContinuousClock.Instant>(
            training: Ontwerp(
                naam: "x",
                onderdelen: [
                    .los(Bouwblok(seconden: 100, vermogen: 200, eindvermogen: 100, eenheid: .watt)),
                    .los(Bouwblok(seconden: 60, vermogen: 150, eindvermogen: 180, eenheid: .watt)),
                ]).training,
            ftp: 195, grenzen: Vermogensgrenzen(laagste: 40, hoogste: 205))
        rit.start(op: begin)
        func doel(_ na: Double) -> Int { rit.stand(op: begin.advanced(by: .seconds(na))).doel.watt }
        #expect([0, 50, 99, 100, 130].map { doel($0) } == [200, 150, 101, 150, 165])
        #expect(rit.stand(op: begin.advanced(by: .seconds(95))).volgendDoel?.watt == 150)
        rit.zwaarder()
        rit.zwaarder()
        #expect(doel(0) == 205)
        #expect(doel(50) == 160)
        // Het eind van een opbouw telt mee: daar kan het nog zwaarder.
        for _ in 0..<50 { rit.zwaarder() }
        #expect(rit.verschil == 105)
    }

    @Test func wijzigenBewaartInHetzelfdeBestand() async throws {
        try await metMap { map in
            let bestand = try map.bewaar(voorbeeld)
            let tweede = try map.bewaar(voorbeeld)
            #expect(bestand != tweede)
            var ontwerp = voorbeeld
            ontwerp.naam = "Anders"
            #expect(try map.bewaar(ontwerp, als: bestand) == bestand)
            #expect(map.lees().bewaard.map(\.bestand) == [bestand, tweede])
            try map.verwijder(bestand)
            #expect(map.lees().bewaard.map(\.bestand) == [tweede])
        }
    }

    @Test func mislukteSchrijfactieLaatDeOudeHeel() async throws {
        try await metMap { map in
            let bestand = try map.bewaar(voorbeeld)
            let plek = map.plek.appending(path: bestand)
            let oud = try Data(contentsOf: plek)

            var ongeldig = voorbeeld
            ongeldig.onderdelen = []
            #expect(throws: Ontwerpfout.geenBlokken) { try map.bewaar(ongeldig, als: bestand) }
            #expect(try Data(contentsOf: plek) == oud)

            var ander = voorbeeld
            ander.naam = "Nieuw"
            let bestanden = FileManager.default
            try bestanden.setAttributes([.posixPermissions: 0o500], ofItemAtPath: map.plek.path)
            defer {
                try? bestanden.setAttributes(
                    [.posixPermissions: 0o700], ofItemAtPath: map.plek.path)
            }
            #expect(throws: (any Error).self) { try map.bewaar(ander, als: bestand) }
            #expect(try Data(contentsOf: plek) == oud)
        }
    }

    @Test func onleesbareBestandenZijnTeZien() async throws {
        try await metMap { map in
            let goed = try map.bewaar(voorbeeld)
            let tekst = try String(contentsOf: map.plek.appending(path: goed), encoding: .utf8)
            func zet(_ naam: String, _ inhoud: String) throws {
                try Data(inhoud.utf8).write(to: map.plek.appending(path: "\(naam).riteiland"))
            }
            try zet("a leeg", "")
            try zet("b half", String(tekst.dropLast(40)))
            try zet("c nieuw", #"{"versie": 2, "iets": "anders"}"#)
            try zet("d zwaar", tekst.replacing("900", with: "9000"))
            try zet("e keer", tekst.replacing("\"keer\" : 3", with: "\"keer\" : 9223372036854775807"))
            let inhoud = map.lees()
            #expect(inhoud.bewaard.map(\.bestand) == [goed])
            #expect(inhoud.mislukt.map(\.reden) == [
                "Dit is geen leesbare training.", "Dit is geen leesbare training.",
                "Deze training is gemaakt met een nieuwere versie van de app.",
                "Onderdeel 3 klopt niet.", "Onderdeel 2 klopt niet.",
            ])
        }
    }

    @Test func eenOnleesbareMapIsGeenLegeLijst() throws {
        let plek = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data().write(to: plek)
        defer { try? FileManager.default.removeItem(at: plek) }
        #expect(Ontwerpmap(plek).lees().mislukt.count == 1)
        #expect(Ontwerpmap(plek.appendingPathExtension("weg")).lees().mislukt.isEmpty)
    }

    @Test func rareNamenGevenEenGeldigeBestandsnaam() async throws {
        try await metMap { map in
            for naam in ["../../weg", "...", String(repeating: "각", count: 300), "🚴"] {
                var ontwerp = voorbeeld
                ontwerp.naam = naam
                _ = try map.bewaar(ontwerp)
            }
            #expect(map.lees().bewaard.count == 4)
        }
    }

    @Test func watErMisIs() {
        let blok = Bouwblok(seconden: 14_400, vermogen: 50, eenheid: .procent)
        #expect(Ontwerp(naam: " ", onderdelen: [.los(blok)]).fout == .geenNaam)
        #expect(Ontwerp(naam: "x", onderdelen: []).fout == .geenBlokken)
        #expect(Ontwerp(naam: "x", onderdelen: [.herhaling(3, [])]).fout == .ongeldigOnderdeel(nummer: 1))
        #expect(Ontwerp(naam: "x", onderdelen: [.herhaling(6, [blok])]).fout == nil)
        #expect(Ontwerp(naam: "x", onderdelen: [.herhaling(7, [blok])]).fout == .teLang)
    }

    @Test func waarschuwtBuitenDeGrenzen() {
        let grenzen = Vermogensgrenzen(laagste: 40, hoogste: 300)
        func tekst(_ begin: Int, naar eind: Int? = nil, _ eenheid: Bouwblok.Eenheid) -> String? {
            Bouwblok(seconden: 60, vermogen: begin, eindvermogen: eind, eenheid: eenheid)
                .waarschuwing(ftp: 200, grenzen: grenzen)
        }
        #expect(tekst(300, .watt) == nil)
        #expect(tekst(150, .procent) == nil)
        #expect(tekst(151, .procent) == "302 W is meer dan je maximum. De trainer krijgt 300 W.")
        #expect(tekst(100, naar: 350, .watt) == "350 W is meer dan je maximum. De trainer krijgt 300 W.")
        #expect(tekst(15, naar: 200, .procent) == "400 W is meer dan je maximum. De trainer krijgt 300 W. "
            + "30 W is te laag. De trainer krijgt 40 W.")
        #expect(tekst(15, .procent) == "30 W is te laag. De trainer krijgt 40 W.")
    }

    @Test func wisselenVanEenheidHoudtHetEvenZwaar() {
        var blok = Bouwblok(seconden: 60, vermogen: 75, eindvermogen: 100, eenheid: .procent)
        blok.wissel(naar: .watt, ftp: 195)
        #expect([blok.vermogen, blok.eindvermogen] == [146, 195])
        blok.wissel(naar: .procent, ftp: 195)
        #expect([blok.vermogen, blok.eindvermogen] == [75, 100])
    }

    @Test func verplaatsenEnKopieren() {
        var rij = voorbeeld.onderdelen
        let namen = rij.map(\.id)
        rij.verplaats(namen[0], met: -1)
        #expect(rij.map(\.id) == namen)
        rij.verplaats(namen[0], met: 1)
        #expect(rij.map(\.id) == [namen[1], namen[0], namen[2]])
        let kopie = rij[0].kopie
        rij.voegToe(kopie, na: namen[1])
        #expect(rij.map(\.id) == [namen[1], kopie.id, namen[0], namen[2]])
        #expect(Set(rij.flatMap(\.blokken).map(\.id)).count == 6)
    }

    @Test(arguments: [
        ("5", 300), ("5:", 300), ("5:30", 330), ("0:05", 5), ("90:00", 5400), (" 2:0 ", 120),
        ("", nil), (":30", nil), ("1:60", nil), ("1:2:3", nil), ("-5", nil), ("x", nil),
        ("99999999999999999999", nil),
    ])
    func duur(tekst: String, seconden: Int?) {
        #expect(Duurtekst.lees(tekst) == seconden)
    }

    @Test func duurSchrijven() {
        #expect([5, 60, 330, 5400].map(Duurtekst.schrijf) == ["0:05", "1:00", "5:30", "90:00"])
    }
}
