import Foundation
import RitEilandKern
import Testing

@Suite struct ZwoTests {
    private func bestand(_ blokken: String) -> Data {
        Data("""
            <?xml version="1.0" encoding="UTF-8"?>
            <workout_file>
              <author>Iemand</author>
              <name> Proef &amp; meer </name>
              <description>Twee blokken</description>
              <tags><tag name="x"/></tags>
              <workout>\(blokken)</workout>
            </workout_file>
            """.utf8)
    }

    @Test func leestNaamEnBlokken() throws {
        let training = try Zwo.lees(bestand("""
            <SteadyState Duration="120" Power="0.4103" Cadence="88"/>
            <SteadyState Duration="60" Power="1.2"><textevent timeoffset="5" message="Kom op"/></SteadyState>
            """))
        #expect(training == Training(
            naam: "Proef & meer", beschrijving: "Twee blokken",
            blokken: [
                Blok(duur: .seconds(120), deelVanFTP: 0.4103, cadans: 88),
                Blok(duur: .seconds(60), deelVanFTP: 1.2),
            ]))
        #expect(training.duur == .seconds(180))
        #expect(training.samenvatting(ftp: 195) == "3 min · 80 tot 234 W")
    }

    @Test func eenOnbekendBlokIsEenFout() {
        #expect(throws: Zwofout.onbekendBlok("Warmup")) {
            try Zwo.lees(bestand("""
                <SteadyState Duration="60" Power="0.5"/>
                <Warmup Duration="600" PowerLow="0.25" PowerHigh="0.75"/>
                """))
        }
    }

    @Test(arguments: [
        ("", "0.5", "duur"), ("0", "0.5", "duur"), ("-5", "0.5", "duur"), ("nan", "0.5", "duur"),
        ("1e99", "0.5", "duur"), ("60", "", "Power"), ("60", "0", "Power"), ("60", "-1", "Power"),
        ("60", "nan", "Power"), ("60", "inf", "Power"), ("60", "11", "Power"),
    ])
    func ongeldigeWaardes(duur: String, power: String, veld: String) {
        #expect(throws: Zwofout.ongeldigBlok(nummer: 2, veld: veld)) {
            try Zwo.lees(bestand("""
                <SteadyState Duration="60" Power="0.5"/>
                <SteadyState Duration="\(duur)" Power="\(power)"/>
                """))
        }
    }

    @Test func afstandEnTweeTrainingenZijnEenFout() {
        let tekst = String(decoding: bestand("<SteadyState Duration=\"60\" Power=\"0.5\"/>"), as: UTF8.self)
        let afstand = tekst.replacing("<workout>", with: "<durationType>distance</durationType><workout>")
        #expect(throws: Zwofout.inAfstand) { try Zwo.lees(Data(afstand.utf8)) }
        let dubbel = tekst.replacing(
            "</workout>", with: "</workout><workout><SteadyState Duration=\"60\" Power=\"1\"/></workout>")
        #expect(throws: Zwofout.meerDanEenTraining) { try Zwo.lees(Data(dubbel.utf8)) }
    }

    @Test(arguments: [("88.0", 88), ("0", nil), ("1e99", nil), ("nan", nil), ("x", nil)])
    func cadans(tekst: String, verwacht: Int?) throws {
        let training = try Zwo.lees(
            bestand("<SteadyState Duration=\"60\" Power=\"0.5\" Cadence=\"\(tekst)\"/>"))
        #expect(training.blokken.first?.cadans == verwacht)
    }

    @Test func geenTraining() {
        #expect(throws: Zwofout.geenBlokken) { try Zwo.lees(bestand("")) }
        #expect(throws: Zwofout.geenLeesbaarBestand) { try Zwo.lees(Data("hallo".utf8)) }
        #expect(throws: Zwofout.geenLeesbaarBestand) { try Zwo.lees(Data()) }
        #expect(throws: Zwofout.geenLeesbaarBestand) { try Zwo.lees(Data("<html/>".utf8)) }
        // Afgebroken bestand: liever een fout dan een halve training.
        #expect(throws: Zwofout.geenLeesbaarBestand) {
            try Zwo.lees(bestand("<SteadyState Duration=\"60\" Power=\"0.5\"/>").dropLast(30))
        }
    }

    @Test func mapMetGoedeEnKapotteBestanden() throws {
        let map = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: map) }
        let goed = bestand("<SteadyState Duration=\"60\" Power=\"0.5\"/>")
        try goed.write(to: map.appending(path: "goed.zwo"))
        try Data(String(decoding: goed, as: UTF8.self).replacing(" Proef &amp; meer ", with: "").utf8)
            .write(to: map.appending(path: "zonder naam.zwo"))
        try Data("kapot".utf8).write(to: map.appending(path: "kapot.zwo"))
        try Data("iets anders".utf8).write(to: map.appending(path: "lees.txt"))

        let inhoud = Trainingenmap(map)
        #expect(inhoud.trainingen.map(\.naam) == ["Proef & meer", "zonder naam"])
        #expect(inhoud.mislukt.map(\.bestand) == ["kapot.zwo"])
        #expect(inhoud.mislukt.map(\.reden) == ["Dit is geen leesbaar .zwo-bestand."])
        #expect(Trainingenmap(map.appending(path: "bestaat-niet")).trainingen.isEmpty)
    }
}
