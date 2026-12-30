import CoreGraphics
import EilandBeeld
import Testing

/// De maten hieronder zijn verzonnen, geen meting van een echte MacBook.
@Suite struct EilandplekTests {
    @Test func sluitAanOpDeUitsparingDieMacOSMeldt() {
        let plek = Eilandplek(
            scherm: CGRect(x: 0, y: 0, width: 1500, height: 1000), veiligeRandBoven: 38,
            links: CGRect(x: 0, y: 962, width: 655, height: 38),
            rechts: CGRect(x: 845, y: 962, width: 655, height: 38))
        #expect(plek.uitsparing == Uitsparing(breedte: 190, hoogte: 38, isNep: false))
        #expect(plek.vlak(voor: CGSize(width: 600, height: 38))
            == CGRect(x: 450, y: 962, width: 600, height: 38))
    }

    @Test func volgtDeUitsparingAlsDieNietInHetMiddenZit() {
        let plek = Eilandplek(
            scherm: CGRect(x: 0, y: 0, width: 1500, height: 1000), veiligeRandBoven: 30,
            links: CGRect(x: 0, y: 970, width: 600, height: 30),
            rechts: CGRect(x: 800, y: 970, width: 700, height: 30))
        #expect(plek.bovenMidden == CGPoint(x: 700, y: 1000))
    }

    @Test func schermZonderUitsparingKrijgtEenNep() {
        // Een tweede scherm links onder het hoofdscherm heeft een negatieve plek.
        let plek = Eilandplek(
            scherm: CGRect(x: -1920, y: -200, width: 1920, height: 1080), veiligeRandBoven: 0,
            links: nil, rechts: nil)
        #expect(plek.uitsparing == .nep)
        #expect(plek.vlak(voor: CGSize(width: 500, height: 80))
            == CGRect(x: -1210, y: 800, width: 500, height: 80))
    }
}
