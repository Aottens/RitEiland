import CoreGraphics
import Foundation
import ImageIO
import RitEilandKern
import Testing

@testable import EilandBeeld

@MainActor
@Suite struct EilandAfbeeldingTests {
    /// De pixels van een afbeelding, met (0, 0) linksboven.
    private struct Pixels {
        let breedte: Int
        let hoogte: Int
        private var waardes: [UInt8]

        init(_ beeld: CGImage) throws {
            breedte = beeld.width
            hoogte = beeld.height
            waardes = [UInt8](repeating: 0, count: breedte * hoogte * 4)
            let (b, h) = (breedte, hoogte)
            try waardes.withUnsafeMutableBytes { buffer in
                let context = try #require(
                    CGContext(
                        data: buffer.baseAddress, width: b, height: h, bitsPerComponent: 8,
                        bytesPerRow: b * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(beeld, in: CGRect(x: 0, y: 0, width: b, height: h))
            }
        }

        /// De felste kleur in een gebied, van 0 (zwart) tot 255.
        func felste(x: Range<Int>, y: Range<Int>) -> UInt8 {
            var hoogste: UInt8 = 0
            for rij in y {
                for kolom in x {
                    let plek = (rij * breedte + kolom) * 4
                    hoogste = max(hoogste, waardes[plek], waardes[plek + 1], waardes[plek + 2])
                }
            }
            return hoogste
        }
    }

    private let echteMaat = Uitsparing(breedte: 180, hoogte: 34, isNep: false)

    @Test func middenIsHelemaalZwartEnDeKantenNiet() throws {
        let pixels = try Pixels(EilandAfbeelding.teken(.voorbeeld, uitsparing: echteMaat, schaal: 1))
        let midden = pixels.breedte / 2
        #expect(pixels.felste(x: midden - 90..<midden + 90, y: 0..<34) == 0)
        #expect(pixels.felste(x: midden - 280..<midden - 90, y: 0..<34) > 200)
        #expect(pixels.felste(x: midden + 90..<midden + 280, y: 0..<34) > 200)
    }

    @Test func nepUitsparingTekentEenCamera() throws {
        let pixels = try Pixels(EilandAfbeelding.teken(.voorbeeld, uitsparing: .nep, schaal: 1))
        let midden = pixels.breedte / 2
        let camera = pixels.felste(x: midden - 90..<midden + 90, y: 0..<34)
        #expect(camera > 10)
        #expect(camera < 100)
    }

    /// Lange waardes mogen niet in het midden of buiten het eiland komen.
    @Test func langeWaardesBlijvenAanHunKant() throws {
        let lang = EilandWaardes(
            doel: 1000, gemeten: 1000, cadans: 188, hartslag: 188,
            resterend: .seconds(4800), verschil: -100, volgendDoel: 1000)
        let pixels = try Pixels(EilandAfbeelding.teken(lang, uitsparing: echteMaat, schaal: 1))
        let midden = pixels.breedte / 2
        let kant = Int(EilandView.breedtePerKant)
        #expect(pixels.felste(x: midden - 90..<midden + 90, y: 0..<34) == 0)
        // De buitenste strook van 2 punten blijft zwart, onder de rechte bovenhoek.
        #expect(pixels.felste(x: midden - 90 - kant..<midden - 88 - kant, y: 0..<20) == 0)
        #expect(pixels.felste(x: midden + 88 + kant..<midden + 90 + kant, y: 0..<20) == 0)
    }

    @Test func elkeRedenVoorEenPauzeZietErAndersUit() throws {
        let beelden = try [Pauzereden?.none, .zelf, .nietGetrapt, .trainerWeg].map {
            let beeld = try EilandAfbeelding.teken(
                .voorbeeld, uitsparing: echteMaat, pauze: $0, schaal: 1)
            let pixels = try Pixels(beeld)
            let midden = pixels.breedte / 2
            // De tekst past naast de camera.
            #expect(pixels.felste(x: midden - 92..<midden + 90, y: 0..<34) == 0)
            return try #require(beeld.dataProvider?.data as Data?)
        }
        #expect(Set(beelden).count == 4)
    }

    @Test func bewaartEenLeesbarePNG() throws {
        let map = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: map) }
        let bestand = map.appending(path: "sub/eiland.png")
        let beeld = try EilandAfbeelding.teken(.voorbeeld)

        try EilandAfbeelding.bewaar(beeld, als: bestand)

        let bron = try #require(CGImageSourceCreateWithURL(bestand as CFURL, nil))
        #expect(CGImageSourceGetType(bron) as String? == "public.png")
        let gelezen = try #require(CGImageSourceCreateImageAtIndex(bron, 0, nil))
        #expect(gelezen.width == beeld.width)
        #expect(gelezen.height == beeld.height)
    }

    @Test func schaalMaaktDeAfbeeldingGroter() throws {
        let klein = try EilandAfbeelding.teken(.voorbeeld, schaal: 1)
        let groot = try EilandAfbeelding.teken(.voorbeeld, schaal: 2)
        #expect(groot.width == 2 * klein.width)
        #expect(groot.height == 2 * klein.height)
    }

    /// Ook bij een lage uitsparing blijft de onderste rij pixels leeg.
    @Test(arguments: [24, 28, 34, 44])
    func tekstPastInDeHoogteVanDeUitsparing(hoogte: Int) throws {
        let uitsparing = Uitsparing(breedte: 180, hoogte: CGFloat(hoogte), isNep: false)
        let pixels = try Pixels(EilandAfbeelding.teken(.voorbeeld, uitsparing: uitsparing, schaal: 1))
        let midden = pixels.breedte / 2
        #expect(pixels.felste(x: midden - 250..<midden + 250, y: hoogte - 1..<hoogte) == 0)
        #expect(pixels.felste(x: midden - 250..<midden + 250, y: 0..<1) == 0)
    }

    @Test func opengeklaptStaanErKnoppenOnderDeBalk() throws {
        let dicht = EilandView.maat(uitsparing: echteMaat, isOpen: false)
        let open = EilandView.maat(uitsparing: echteMaat, isOpen: true)
        #expect(open.width == dicht.width)
        let pixels = try Pixels(
            EilandAfbeelding.teken(.voorbeeld, uitsparing: echteMaat, isOpen: true, schaal: 1))
        let midden = pixels.breedte / 2
        #expect(pixels.felste(x: midden - 90..<midden + 90, y: 0..<34) == 0)
        #expect(pixels.felste(x: midden - 90..<midden + 90, y: 34..<Int(open.height)) > 200)
    }
}
