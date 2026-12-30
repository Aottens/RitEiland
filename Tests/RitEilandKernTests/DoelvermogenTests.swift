import RitEilandKern
import Testing

@Suite struct DoelvermogenTests {
    @Test(arguments: [
        (-10, 40), (0, 40), (39, 40), (40, 40), (120, 120), (250, 250), (251, 250), (9999, 250),
    ])
    func blijftBinnenDeGrenzen(gevraagd: Int, verwacht: Int) {
        #expect(Doelvermogen(gevraagd).watt == verwacht)
    }

    @Test func grenzenZijnInstelbaar() {
        let grenzen = Vermogensgrenzen(laagste: 60, hoogste: 200)
        #expect(Doelvermogen(50, grenzen: grenzen).watt == 60)
        #expect(Doelvermogen(210, grenzen: grenzen).watt == 200)
    }

    @Test func grenzenZijnNooitRuimerDan40Tot250() {
        let ruim = Vermogensgrenzen(laagste: 0, hoogste: 5000)
        #expect(Doelvermogen(9999, grenzen: ruim).watt == 250)
        #expect(Doelvermogen(0, grenzen: ruim).watt == 40)
        let teHoog = Vermogensgrenzen(laagste: 300, hoogste: 400)
        #expect(Doelvermogen(350, grenzen: teHoog).watt == 250)
    }
}
