import RitEilandKern
import Testing

@Suite struct EilandWaardesTests {
    private func waardes(resterend: Duration = .zero, verschil: Int = 0) -> EilandWaardes {
        EilandWaardes(
            doel: 120, gemeten: nil, cadans: nil, hartslag: nil,
            resterend: resterend, verschil: verschil)
    }

    @Test(arguments: [
        (Duration.zero, "0:00"), (.milliseconds(1), "0:01"), (.seconds(9), "0:09"),
        (.seconds(60), "1:00"), (.milliseconds(244_500), "4:05"), (.seconds(4800), "80:00"),
        (.seconds(-5), "0:00"),
    ])
    func resterendeTijd(duur: Duration, verwacht: String) {
        #expect(waardes(resterend: duur).resterendTekst == verwacht)
    }

    @Test func verschilHeeftAltijdEenTeken() {
        #expect(waardes(verschil: 10).verschilTekst == "+10 W")
        #expect(waardes(verschil: -5).verschilTekst == "-5 W")
        #expect(waardes(verschil: 0).verschilTekst == nil)
    }

    @Test func onbekendeWaardeIsEenStreepje() {
        #expect(waardes().gemetenTekst == "–")
        #expect(waardes().cadansTekst == "–")
        #expect(waardes().hartslagTekst == "–")
        #expect(waardes().doelTekst == "120 W")
    }

    @Test func elkeWaardeStaatOpZijnEigenPlek() {
        let waardes = EilandWaardes(
            doel: 130, gemeten: 128, cadans: 88, hartslag: 121, resterend: .zero)
        #expect(waardes.doelTekst == "130 W")
        #expect(waardes.gemetenTekst == "128 W")
        #expect(waardes.cadansTekst == "88")
        #expect(waardes.hartslagTekst == "121")
    }
}
