import RitEilandKern
import Testing

@Suite struct DoelvermogenTests {
    @Test(arguments: [
        (-10, 40), (0, 40), (39, 40), (40, 40), (120, 120), (600, 600), (601, 600), (9999, 600),
    ])
    func blijftBinnenDeGrenzen(gevraagd: Int, verwacht: Int) {
        #expect(Doelvermogen(gevraagd).watt == verwacht)
    }

    @Test func grenzenZijnInstelbaar() {
        let grenzen = Vermogensgrenzen(laagste: 60, hoogste: 200)
        #expect(Doelvermogen(50, grenzen: grenzen).watt == 60)
        #expect(Doelvermogen(210, grenzen: grenzen).watt == 200)
        let hoger = Vermogensgrenzen(laagste: 40, hoogste: 800)
        #expect(Doelvermogen(700, grenzen: hoger).watt == 700)
    }

    @Test func grenzenZijnNooitRuimerDan40Tot1000() {
        let ruim = Vermogensgrenzen(laagste: 0, hoogste: 5000)
        #expect(Doelvermogen(9999, grenzen: ruim).watt == 1000)
        #expect(Doelvermogen(0, grenzen: ruim).watt == 40)
        let teHoog = Vermogensgrenzen(laagste: 1100, hoogste: 1200)
        #expect(Doelvermogen(1150, grenzen: teHoog).watt == 1000)
    }
}
