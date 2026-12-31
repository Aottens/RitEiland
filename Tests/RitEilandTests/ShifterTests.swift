import AppKit
import Proefradio
import RitEilandKern
import Testing

@testable import RitEiland

private let click = GevondenApparaat(id: UUID(), naam: "Zwift Click")
private let rechts = GevondenApparaat(id: UUID(), naam: "Zwift Play rechts")
private let links = GevondenApparaat(id: UUID(), naam: "Zwift Play links")

@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct ShifterTests {
    private let leeg = Trainingenmap(URL(filePath: "/bestaat-niet"))
    private let lang = Training(
        naam: "Lang", blokken: [Blok(duur: .seconds(600), vermogen: .watt(100))])

    private func metClick(hoogsteDoel: Int = 600) -> Instellingenopslag {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(hoogsteDoel: hoogsteDoel, shifters: [click]))
        return opslag
    }

    private func rijder(_ apparatuur: Apparatuur, nabeeld: Duration = .zero) -> Rijder {
        Rijder(
            map: leeg, apparatuur: apparatuur, ritmap: proefritmap(),
            toetsenbord: Proeftoetsenbord(), nabeeld: nabeeld)
    }

    private func verbonden(_ apparatuur: Apparatuur, _ radio: Proefshifter) async throws {
        try await wachtTot {
            apparatuur.shiftertoestanden[click.id] == .verbonden && radio.isGegroet
        }
    }

    @Test func zoekenKiezenBewarenEnVergeten() async throws {
        let opslag = proefopslag()
        let radio = Proefshifter()
        let apparatuur = proefapparatuur(
            opslag: opslag, shifterzoeker: Proefzoeker(berichten: [.gevonden(click)]),
            shifterradios: [click.id: radio])
        apparatuur.shifters.zoek()
        try await wachtTot { apparatuur.shifters.gevonden == [click] }
        #expect(!apparatuur.trainers.zoekt && !apparatuur.hartslagmeters.zoekt)

        apparatuur.kiesShifter(click)
        try await verbonden(apparatuur, radio)
        #expect(opslag.lees().shifters == [click])
        // Nog een keer kiezen geeft geen tweede.
        apparatuur.kiesShifter(click)
        #expect(opslag.lees().shifters == [click])
        #expect(radio.pogingen == 1)

        apparatuur.vergeetShifter(click)
        #expect(opslag.lees().shifters.isEmpty)
        #expect(apparatuur.shiftertoestanden.isEmpty)
        try await wachtTot { !radio.isAangesloten }
        apparatuur.stopMetZoeken()
        #expect(!apparatuur.shifters.zoekt)
    }

    @Test func eenVergetenShifterBlijftNietInHetGeheugen() async throws {
        weak var zwak: Proefshifter?
        let apparatuur = Apparatuur(
            opslag: metClick(), maakShifterradio: { _ in
                let radio = Proefshifter()
                zwak = radio
                return radio
            })
        apparatuur.begin()
        try await wachtTot { apparatuur.shiftertoestanden[click.id] == .verbonden }
        apparatuur.vergeetShifter(click)
        try await wachtTot { zwak == nil }
    }

    @Test func schakelenInEenRitVasthoudenWegEnTerug() async throws {
        let radio = Proefshifter()
        let apparatuur = proefapparatuur(opslag: metClick(), shifterradios: [click.id: radio])
        let rijder = rijder(apparatuur)
        apparatuur.begin()
        try await verbonden(apparatuur, radio)
        // Voor de rit doet een druk niets.
        radio.druk(.zwaarder)
        try await Task.sleep(for: .milliseconds(300))
        rijder.start(lang)
        try await wachtTot { rijder.beeld?.waardes.doel == 100 }
        #expect(rijder.beeld?.waardes.verschil == 0)

        radio.druk(.zwaarder)
        radio.druk(.zwaarder)
        try await wachtTot { rijder.beeld?.waardes.doel == 110 }
        #expect(rijder.beeld?.waardes.verschilTekst == "+10 W")
        radio.druk(.lichter)
        try await wachtTot { rijder.beeld?.waardes.verschil == 5 }

        // Vasthouden, met de verbinding die halverwege wegvalt.
        radio.zet(min: true)
        for _ in 0..<20 { radio.herhaal() }
        radio.valWeg()
        try await wachtTot { rijder.beeld?.waardes.verschil == 0 }
        try await Task.sleep(for: .milliseconds(600))
        #expect(rijder.beeld?.pauze == nil)
        #expect(rijder.beeld?.waardes.gemeten != nil)
        radio.komTerug()
        try await verbonden(apparatuur, radio)
        radio.herhaal()
        radio.zet(min: false)
        radio.druk(.zwaarder)
        try await wachtTot { rijder.beeld?.waardes.verschil == 5 }
        try teken(
            Hoofdvenster(rijder: rijder, ontwerpen: geenOntwerpen()),
            maat: NSSize(width: 760, height: 480), als: "hoofdvenster-shifter")

        rijder.stop()
        radio.druk(.zwaarder)
        try await Task.sleep(for: .milliseconds(300))
        rijder.start(lang)
        try await wachtTot { rijder.beeld != nil }
        #expect(rijder.beeld?.waardes.verschil == 0)
        rijder.stop()
    }

    /// De Click en beide Play-controllers tegelijk, waarvan er één wegvalt.
    @Test func linksEnRechtsSchakelenLosVanElkaar() async throws {
        let radios = [
            click.id: Proefshifter(), rechts.id: Proefshifter(.playRechts), links.id: Proefshifter(.playLinks),
        ]
        let opslag = proefopslag()
        let apparatuur = proefapparatuur(
            opslag: opslag, shifterzoeker: Proefzoeker(berichten: [.gevonden(rechts), .gevonden(links)]),
            shifterradios: radios)
        apparatuur.shifters.zoek()
        try await wachtTot { apparatuur.shifters.gevonden == [rechts, links] }
        for shifter in [click, rechts, links] {
            // Kiezen stopt het zoeken niet: de andere kant moet er ook nog bij.
            #expect(apparatuur.shifters.zoekt)
            apparatuur.kiesShifter(shifter)
        }
        #expect(opslag.lees().shifters == [click, rechts, links])
        func alles() -> Bool {
            apparatuur.shiftertoestanden.values.allSatisfy { $0 == .verbonden }
                && radios.values.allSatisfy(\.isGegroet)
        }
        try await wachtTot(alles)
        let rijder = rijder(apparatuur)
        rijder.start(lang)
        try await wachtTot { rijder.beeld?.waardes.doel == 100 }

        radios[rechts.id]?.zet(plus: true)
        for _ in 0..<20 { radios[rechts.id]?.herhaal() }
        radios[rechts.id]?.zet(plus: false)
        radios[rechts.id]?.druk(.zwaarder)
        try await wachtTot { rijder.beeld?.waardes.verschil == 10 }
        radios[links.id]?.druk(.lichter)
        try await wachtTot { rijder.beeld?.waardes.verschil == 5 }

        radios[rechts.id]?.valWeg()
        try await wachtTot { apparatuur.shiftertoestanden[rechts.id] != .verbonden }
        radios[links.id]?.druk(.lichter)
        try await wachtTot { rijder.beeld?.waardes.verschil == 0 }
        #expect(rijder.beeld?.pauze == nil)
        radios[rechts.id]?.komTerug()
        try await wachtTot(alles)
        radios[rechts.id]?.druk(.zwaarder)
        try await wachtTot { rijder.beeld?.waardes.verschil == 5 }
        try teken(
            Hoofdvenster(rijder: rijder, ontwerpen: geenOntwerpen()),
            maat: NSSize(width: 760, height: 480), als: "hoofdvenster-shifters")
        rijder.stop()
        try teken(
            Instellingenvenster(rijder: rijder), maat: NSSize(width: 500, height: 1000),
            als: "instellingen-shifters")
        apparatuur.vergeetShifter(rechts)
        #expect(opslag.lees().shifters == [click, links])
    }

    /// Firmware 2 geeft beide kanten door over één verbinding, misschien zelfs
    /// over twee tegelijk.
    @Test func eenDrukDieOverTweeVerbindingenKomtIsEenStap() async throws {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(shifters: [rechts, links]))
        let radios = [rechts.id: Proefshifter(.playSamen), links.id: Proefshifter(.playSamen)]
        let apparatuur = proefapparatuur(opslag: opslag, shifterradios: radios)
        let rijder = rijder(apparatuur)
        apparatuur.begin()
        try await wachtTot {
            apparatuur.shiftertoestanden.values.allSatisfy { $0 == .verbonden }
                && radios.values.allSatisfy(\.isGegroet)
        }
        rijder.start(lang)
        try await wachtTot { rijder.beeld?.waardes.doel == 100 }
        for radio in radios.values { radio.druk(.zwaarder) }
        try await wachtTot { rijder.beeld?.waardes.verschil == 5 }
        try await Task.sleep(for: .milliseconds(400))
        #expect(rijder.beeld?.waardes.verschil == 5)
        for radio in radios.values { radio.druk(.lichter) }
        try await wachtTot { rijder.beeld?.waardes.verschil == 0 }
        try await Task.sleep(for: .milliseconds(400))
        #expect(rijder.beeld?.waardes.verschil == 0)
        rijder.stop()
    }

    @Test func hetDoelBlijftBinnenDeGrenzen() async throws {
        let radio = Proefshifter()
        let apparatuur = proefapparatuur(
            opslag: metClick(hoogsteDoel: 110), shifterradios: [click.id: radio])
        let rijder = rijder(apparatuur)
        apparatuur.begin()
        try await verbonden(apparatuur, radio)
        rijder.start(lang)
        try await wachtTot { rijder.beeld?.waardes.doel == 100 }
        for _ in 0..<10 { radio.druk(.zwaarder) }
        try await wachtTot { rijder.beeld?.waardes.doel == 110 }
        for _ in 0..<40 { radio.druk(.lichter) }
        try await wachtTot { rijder.beeld?.waardes.doel == 40 }
        rijder.stop()
    }

    @Test func naDeLaatsteSecondeDoetEenDrukNiets() async throws {
        let radio = Proefshifter()
        let apparatuur = proefapparatuur(opslag: metClick(), shifterradios: [click.id: radio])
        let rijder = rijder(apparatuur, nabeeld: .seconds(30))
        apparatuur.begin()
        try await verbonden(apparatuur, radio)
        rijder.start(Training(naam: "Kort", blokken: [Blok(duur: .seconds(1), vermogen: .watt(100))]))
        try await wachtTot { rijder.beeld?.stand.isKlaar == true }
        radio.druk(.zwaarder)
        try await Task.sleep(for: .milliseconds(300))
        #expect(rijder.beeld?.waardes.verschil == 0)
        rijder.stop()
    }

    /// De rit, de trainer en het afsluiten wachten nooit op een shifter.
    @Test(arguments: [Trainerfout.onbereikbaar, .bluetoothUit, .nietGeschikt])
    func eenShifterDieErNietIsHoudtNietsOp(fout: Trainerfout) async throws {
        let radio = Proefshifter()
        radio.geef(fout)
        let rijder = rijder(proefapparatuur(opslag: metClick(), shifterradios: [click.id: radio]))
        rijder.apparatuur.begin()
        rijder.start(lang)
        try await wachtTot { rijder.apparatuur.shiftertoestanden[click.id] == .fout(fout) }
        try await wachtTot { rijder.beeld?.waardes.gemeten != nil }
        #expect(rijder.beeld?.trainerfout == nil)
        rijder.zwaarder()
        try await wachtTot { rijder.beeld?.waardes.verschil == 5 }
        await rijder.sluitAf()
        try await wachtTot { rijder.apparatuur.shiftertoestanden[click.id] == .los }
    }

    @Test func zonderShifterGaatErGeenRadioOpen() async throws {
        let radio = Proefshifter()
        let apparatuur = proefapparatuur(shifterradios: [click.id: radio])
        let rijder = rijder(apparatuur)
        apparatuur.begin()
        rijder.start(lang)
        rijder.zwaarder()
        try await wachtTot { rijder.beeld?.waardes.verschil == 5 }
        #expect(radio.pogingen == 0)
        #expect(apparatuur.shiftertoestanden.isEmpty)
        rijder.stop()
    }

    @Test func ontgrendelenIsDuidelijkEnOpnieuwWerkt() async throws {
        let radio = Proefshifter()
        radio.gedraagJe(.wilOntgrendeling)
        let ander = GevondenApparaat(id: UUID(), naam: "Zwift Click")
        let apparatuur = proefapparatuur(
            opslag: metClick(), shifterzoeker: Proefzoeker(berichten: [.gevonden(ander)]),
            shifterradios: [click.id: radio])
        apparatuur.begin()
        apparatuur.shifters.zoek()
        try await wachtTot {
            apparatuur.shiftertoestanden[click.id] == .ontgrendelen
                && !apparatuur.shifters.gevonden.isEmpty
        }
        #expect(Shifterstand.tekst(.ontgrendelen).contains("Zwift"))
        try teken(
            Instellingenvenster(rijder: rijder(apparatuur)), maat: NSSize(width: 500, height: 1000),
            als: "instellingen-shifter")
        radio.gedraagJe(.gewoon)
        apparatuur.kiesShifter(click)
        try await verbonden(apparatuur, radio)
        #expect(!Shifterstand.tekst(.fout(.nietGeschikt)).contains("Kickr"))
        #expect(Shifterstand.tekst(.fout(.bluetoothUit)) == Trainerfout.bluetoothUit.uitleg)
    }
}
