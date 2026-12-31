import RitEilandKern
import Testing

@Suite struct RitTests {
    private let begin = ContinuousClock().now
    private func na(_ seconden: Double) -> ContinuousClock.Instant {
        begin.advanced(by: .seconds(seconden))
    }

    /// 60 s 80 W, 30 s 120 W, 30 s 200 W.
    private func rit(grenzen: Vermogensgrenzen = .standaard) -> Rit<ContinuousClock.Instant> {
        Rit(
            training: Training(naam: "Proef", blokken: [
                Blok(duur: .seconds(60), deelVanFTP: 0.4),
                Blok(duur: .seconds(30), deelVanFTP: 0.6),
                Blok(duur: .seconds(30), deelVanFTP: 1),
            ]), ftp: 200, grenzen: grenzen)
    }

    @Test func alleTienTrainingenKloppenMetDeAfspraak() throws {
        let map = Trainingenmap(EigenTraining.map)
        #expect(map.mislukt.isEmpty)
        #expect(map.trainingen.map(\.naam) == EigenTraining.alle.map(\.naam))
    }

    @Test(arguments: EigenTraining.alle)
    func duurEnWattages(verwacht: EigenTraining) throws {
        let training = try verwacht.lees()
        #expect(training.naam == verwacht.naam)
        #expect(training.duur == .seconds(verwacht.minuten * 60))
        #expect(training.blokken.map(\.duur) == verwacht.blokken.map { .seconds($0.seconden) })
        #expect(training.blokken.map { $0.watt(ftp: 195) } == verwacht.blokken.map(\.watt))
    }

    @Test func blokwisselOpDeGrens() {
        var rit = rit()
        rit.start(op: na(0))
        #expect(rit.stand(op: na(49.9)).volgendDoel == nil)
        #expect(rit.stand(op: na(50)).volgendDoel?.watt == 120)
        #expect(rit.stand(op: na(59.9)).doel.watt == 80)
        #expect(rit.stand(op: na(60)).doel.watt == 120)
        #expect(rit.stand(op: na(60)).blok == 1)
        #expect(rit.stand(op: na(60)).resterendInBlok == .seconds(30))
        #expect(rit.stand(op: na(60)).resterendInRit == .seconds(60))
    }

    @Test func naHetLaatsteBlokIsDeRitKlaar() {
        var rit = rit()
        rit.start(op: na(0))
        #expect(rit.stand(op: na(115)).volgendDoel == nil)
        #expect(!rit.stand(op: na(119.9)).isKlaar)
        let eind = rit.stand(op: na(120))
        #expect(eind.isKlaar)
        #expect(eind.doel.watt == 50)
        #expect(eind.resterendInRit == .zero)
        #expect(rit.stand(op: na(9999)) == eind)
    }

    @Test func pauzeHoudtDeKlokStilEnHetVerschilVast() {
        var rit = rit()
        rit.start(op: na(0))
        rit.zwaarder()
        rit.zwaarder()
        rit.pauzeer(op: na(20))
        #expect(rit.stand(op: na(500)).resterendInBlok == .seconds(40))
        rit.start(op: na(500))
        #expect(rit.stand(op: na(540)).blok == 1)
        #expect(rit.stand(op: na(540)).doel.watt == 130)
        #expect(rit.verschil == 10)
    }

    @Test func terugzettenGeeftWeerHetDoelVanDeTraining() {
        var rit = rit()
        rit.start(op: na(0))
        rit.zwaarder()
        rit.zwaarder()
        #expect(rit.stand(op: na(0)).doel.watt == 90)
        rit.zetVerschilTerug()
        #expect(rit.verschil == 0)
        #expect(rit.stand(op: na(0)).doel.watt == 80)
        #expect(rit.stand(op: na(60)).doel.watt == 120)
        // Een volgende keer schakelen telt weer vanaf 0.
        rit.lichter()
        #expect(rit.verschil == -5)
    }

    @Test func schakelenGeldtOokVoorHetVolgendeDoelEnBlijftBinnenDeGrenzen() {
        var rit = rit(grenzen: Vermogensgrenzen(laagste: 40, hoogste: 150))
        rit.start(op: na(0))
        rit.zwaarder()
        #expect(rit.stand(op: na(55)).volgendDoel?.watt == 125)
        #expect(rit.stand(op: na(95)).doel.watt == 150)
        for _ in 0..<1000 { rit.lichter() }
        #expect(rit.verschil == -160)
        #expect(rit.stand(op: na(0)).doel.watt == 40)
        for _ in 0..<1000 { rit.zwaarder() }
        #expect(rit.verschil == 70)
        #expect(rit.stand(op: na(0)).doel.watt == 150)
    }

    @Test func schakelenWerktOokAlsElkBlokBovenDeGrensLigt() {
        var rit = rit(grenzen: Vermogensgrenzen(laagste: 40, hoogste: 70))
        rit.start(op: na(0))
        #expect(rit.stand(op: na(0)).doel.watt == 70)
        rit.zwaarder()
        #expect(rit.verschil == 0)
        for _ in 0..<4 { rit.lichter() }
        #expect(rit.stand(op: na(0)).doel.watt == 60)
    }

    @Test func zonderBlokkenMeteenKlaar() {
        var rit = Rit<ContinuousClock.Instant>(training: Training(naam: "Leeg", blokken: []), ftp: 200)
        rit.start(op: na(0))
        #expect(rit.stand(op: na(0)).isKlaar)
    }
}
