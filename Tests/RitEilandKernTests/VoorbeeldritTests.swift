import RitEilandKern
import Testing

@Suite struct VoorbeeldritTests {
    @Test func toontHetVolgendeDoelTienSecondenVanTevoren() {
        let rit = Voorbeeldrit()
        #expect(rit.waardes(na: .milliseconds(29_900)).volgendTekst == nil)
        #expect(rit.waardes(na: .seconds(30)).volgendTekst == "straks 120 W")
        #expect(rit.waardes(na: .seconds(30)).doelTekst == "80 W")
        #expect(rit.waardes(na: .seconds(40)).doelTekst == "120 W")
        #expect(rit.waardes(na: .seconds(40)).volgendTekst == nil)
    }

    @Test func begintNaHetLaatsteBlokOpnieuw() {
        let rit = Voorbeeldrit()
        #expect(rit.waardes(na: .seconds(145)).volgendTekst == "straks 80 W")
        #expect(rit.waardes(na: .seconds(150)) .doelTekst == "80 W")
        #expect(rit.waardes(na: .seconds(150)).resterendTekst == "0:40")
    }

    @Test func schakelenGeldtOokVoorHetVolgendeBlok() {
        var rit = Voorbeeldrit()
        rit.zwaarder()
        rit.zwaarder()
        let waardes = rit.waardes(na: .seconds(35))
        #expect(waardes.doelTekst == "90 W")
        #expect(waardes.verschilTekst == "+10 W")
        #expect(waardes.volgendTekst == "straks 130 W")
        rit.lichter()
        #expect(rit.verschil == 5)
    }

    @Test func schakelenLooptNietEindeloosDoor() {
        var rit = Voorbeeldrit()
        for _ in 0..<1000 { rit.lichter() }
        #expect(rit.verschil == -95)
        for _ in 0..<1000 { rit.zwaarder() }
        #expect(rit.waardes(na: .zero).doel == Vermogensgrenzen.standaard.hoogste)
    }

    @Test func tijdensPauzeIsErGeenVermogen() {
        let waardes = Voorbeeldrit().waardes(na: .seconds(5), trapt: false)
        #expect(waardes.gemetenTekst == "0 W")
        #expect(waardes.cadansTekst == "0")
        #expect(waardes.doelTekst == "80 W")
    }
}
