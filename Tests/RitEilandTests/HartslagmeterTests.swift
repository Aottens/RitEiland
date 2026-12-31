import AppKit
import Proefradio
import RitEilandKern
import Testing

@testable import RitEiland

private let band = GevondenApparaat(id: UUID(), naam: "Borstband 12")

@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct HartslagmeterTests {
    private let leeg = Trainingenmap(URL(filePath: "/bestaat-niet"))
    private let lang = Training(
        naam: "Lang", blokken: [Blok(duur: .seconds(600), vermogen: .watt(100))])

    private func rijder(_ apparatuur: Apparatuur) -> Rijder {
        Rijder(
            map: leeg, apparatuur: apparatuur, ritmap: proefritmap(),
            toetsenbord: Proeftoetsenbord())
    }

    private func metBand() -> Instellingenopslag {
        let opslag = proefopslag()
        opslag.bewaar(Instellingen(hartslagmeter: band))
        return opslag
    }

    @Test func zoekenKiezenBewarenEnVergeten() async throws {
        let opslag = proefopslag()
        let radio = Proefhartslagmeter()
        let apparatuur = proefapparatuur(
            opslag: opslag, hartslagzoeker: Proefzoeker(berichten: [.gevonden(band)]),
            hartslagradio: radio)
        apparatuur.hartslagmeters.zoek()
        try await wachtTot { apparatuur.hartslagmeters.gevonden == [band] }
        // De trainer staat hier los van.
        #expect(apparatuur.trainers.gevonden.isEmpty)
        #expect(!apparatuur.trainers.zoekt)

        apparatuur.kiesHartslagmeter(band)
        #expect(!apparatuur.hartslagmeters.zoekt)
        try await wachtTot { apparatuur.hartslagtoestand == .verbonden }
        #expect(opslag.lees().hartslagmeter == band)
        #expect(opslag.lees().trainer == nil)
        #expect(apparatuur.toestand == .los)

        apparatuur.vergeetHartslagmeter()
        #expect(apparatuur.hartslagtoestand == .los)
        #expect(opslag.lees().hartslagmeter == nil)
        try await wachtTot { !radio.isAangesloten }
    }

    @Test func deBewaardeMeterVerbindtBijHetOpenen() async throws {
        let apparatuur = proefapparatuur(opslag: metBand())
        apparatuur.begin()
        try await wachtTot { apparatuur.hartslagtoestand == .verbonden }
        #expect(apparatuur.trainer == nil)
    }

    @Test func wegEnTerugTijdensEenRit() async throws {
        let radio = Proefhartslagmeter()
        let rijder = rijder(proefapparatuur(opslag: metBand(), hartslagradio: radio))
        rijder.apparatuur.begin()
        rijder.start(lang)
        func wachtOp(_ hartslag: UInt8) async throws {
            try await wachtTot {
                radio.meldHartslag(hartslag)
                return rijder.beeld?.waardes.hartslag == Int(hartslag)
            }
        }
        try await wachtOp(121)
        radio.valWeg()
        try await wachtTot { rijder.beeld?.waardes.hartslag == nil }
        #expect(rijder.beeld?.waardes.hartslagTekst == "–")
        #expect(rijder.beeld?.pauze == nil)
        #expect(rijder.beeld?.waardes.gemeten != nil)
        radio.komTerug()
        try await wachtOp(133)
        try await wachtTot { rijder.apparatuur.hartslagtoestand == .verbonden }
        radio.meldHartslag(133)
        try teken(
            Hoofdvenster(rijder: rijder, ontwerpen: geenOntwerpen()),
            maat: NSSize(width: 760, height: 480), als: "hoofdvenster-hartslag")
        try await wachtTot {
            (rijder.beeld?.stand.resterendInRit).map { $0 < .seconds(598.8) } ?? false
        }
        rijder.stop()
        try await wachtTot { rijder.bewaard != nil }
        // Een echte hartslag maakt van de verzonnen trainer geen echte rit.
        #expect(rijder.bewaard?.isNagebootst == true)
    }

    /// De rit wacht niet op de meter.
    @Test(arguments: [Trainerfout.onbereikbaar, .bluetoothUit, .nietGeschikt])
    func eenMeterDieErNietIsHoudtDeRitNietOp(fout: Trainerfout) async throws {
        let radio = Proefhartslagmeter()
        radio.geef(fout)
        let rijder = rijder(proefapparatuur(opslag: metBand(), hartslagradio: radio))
        rijder.apparatuur.begin()
        rijder.start(lang)
        try await wachtTot { rijder.apparatuur.hartslagtoestand == .fout(fout) }
        try await wachtTot { rijder.beeld?.waardes.gemeten != nil }
        #expect(rijder.beeld?.waardes.hartslag == nil)
        #expect(rijder.beeld?.trainerfout == nil)
        rijder.stop()
        // Ook afsluiten gaat gewoon, en daarna stopt het proberen.
        await rijder.sluitAf()
        try await wachtTot { rijder.apparatuur.hartslagtoestand == .los }
    }

    @Test func tekstBijDeMeter() {
        #expect(Hartslagstand.tekst(.verbonden, hartslag: 121) == "Verbonden: 121 slagen per minuut")
        #expect(Hartslagstand.tekst(.verbonden, hartslag: nil).contains("geen hartslag"))
        #expect(!Hartslagstand.tekst(.fout(.nietGeschikt), hartslag: nil).contains("Kickr"))
        #expect(Hartslagstand.tekst(.fout(.bluetoothUit), hartslag: nil) == Trainerfout.bluetoothUit.uitleg)
    }

    @Test func afbeeldingVanDeInstellingen() async throws {
        let radio = Proefhartslagmeter()
        let ander = GevondenApparaat(id: UUID(), naam: "Horloge 34")
        let apparatuur = proefapparatuur(
            opslag: metBand(), hartslagzoeker: Proefzoeker(berichten: [.gevonden(ander)]),
            hartslagradio: radio)
        apparatuur.begin()
        apparatuur.hartslagmeters.zoek()
        try await wachtTot {
            radio.meldHartslag(121)
            return apparatuur.hartslagmeter?.hartslag == 121
                && apparatuur.hartslagtoestand == .verbonden
                && !apparatuur.hartslagmeters.gevonden.isEmpty
        }
        try teken(
            Instellingenvenster(rijder: rijder(apparatuur)), maat: NSSize(width: 500, height: 720),
            als: "instellingen-hartslag")
    }
}
