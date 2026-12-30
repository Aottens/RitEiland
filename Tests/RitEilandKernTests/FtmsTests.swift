import Foundation
import Testing

@testable import RitEilandKern

/// De verwachte bytes komen uit FTMS 1.0 en het GATT Specification Supplement.
@Suite struct FtmsTests {
    @Test(arguments: [
        (Traineropdracht.vraagBesturing, [0x00]),
        (.start, [0x07]),
        (.doel(Doelvermogen(80)), [0x05, 80, 0]),
        (.doel(Doelvermogen(300)), [0x05, 0x2C, 0x01]),
        // Buiten de grenzen kan niet, wat er ook gevraagd wordt.
        (.doel(Doelvermogen(0)), [0x05, 40, 0]),
        (.doel(Doelvermogen(9999)), [0x05, 0x58, 0x02]),
        (.doel(Doelvermogen(9999, grenzen: .init(laagste: 0, hoogste: 9999))), [0x05, 0xE8, 0x03]),
    ] as [(Traineropdracht, [UInt8])])
    func opdrachten(opdracht: Traineropdracht, bytes: [UInt8]) {
        #expect(opdracht.bericht == Data(bytes))
    }

    @Test func antwoorden() {
        let gelukt = Trainerantwoord(Data([0x80, 0x05, 0x01]))
        #expect(gelukt?.code == 0x05)
        #expect(gelukt?.uitkomst == .gelukt)
        #expect(Trainerantwoord(Data([0x80, 0x00, 0x05]))?.uitkomst == .geenBesturing)
        for fout: [UInt8] in [[], [0x80], [0x80, 0x05], [0x05, 0x05, 0x01], [0x80, 0x05, 0x00]] {
            #expect(Trainerantwoord(Data(fout)) == nil)
        }
    }

    @Test func functies() {
        #expect(Trainerfuncties(Data([0, 0, 0, 0, 0x08, 0, 0, 0]))?.kanDoelVolgen == true)
        // Dezelfde bit in de eerste helft betekent iets anders.
        #expect(Trainerfuncties(Data([0x08, 0, 0, 0, 0, 0, 0, 0]))?.kanDoelVolgen == false)
        #expect(Trainerfuncties(Data([0, 0, 0, 0, 0x08])) == nil)
    }

    @Test func alleenBesturingKwijtTelt() {
        #expect(Ftms.isBesturingKwijt(Data([0xFF])))
        #expect(!Ftms.isBesturingKwijt(Data([0x08, 100, 0])))
        #expect(!Ftms.isBesturingKwijt(Data()))
    }

    // MARK: Indoor Bike Data

    @Test func snelheidCadansEnVermogen() {
        // 30,00 km/u, 88 rpm in halve omwentelingen, 128 W.
        let data = Fietsdata(Data([0x44, 0x00, 0xB8, 0x0B, 176, 0, 128, 0]))
        #expect(data?.cadans == 88)
        #expect(data?.vermogen == 128)
    }

    @Test(arguments: [1, 2])
    func alleVeldenMetWeerstandVan1Of2Bytes(weerstand: Int) {
        var bytes: [UInt8] = [0xFE, 0x1F]  // alles behalve More Data
        bytes += [1, 1, 2, 2, 180, 0, 3, 3, 4, 4, 4]
        bytes += Array(repeating: 9, count: weerstand)
        bytes += [0x2C, 0x01, 5, 5, 6, 6, 6, 6, 6, 7, 8, 9, 9, 10, 10]
        let data = Fietsdata(Data(bytes))
        #expect(data?.cadans == 90)
        #expect(data?.vermogen == 300)
    }

    @Test func gesplitstBerichtHeeftGeenSnelheid() {
        let data = Fietsdata(Data([0x41, 0x00, 100, 0]))
        #expect(data?.vermogen == 100)
        #expect(data?.cadans == nil)
    }

    @Test func negatiefVermogenEnHoogsteCadans() {
        let data = Fietsdata(Data([0x45, 0x00, 0xFF, 0xFF, 0xFF, 0xFF]))
        #expect(data?.vermogen == -1)
        #expect(data?.cadans == 32768)
    }

    /// Een half bericht geeft nooit een verkeerd getal.
    @Test func afgekaptBerichtTeltNiet() {
        let heel: [UInt8] = [0x44, 0x00, 0xB8, 0x0B, 176, 0, 128, 0]
        for lengte in 0..<heel.count {
            #expect(Fietsdata(Data(heel.prefix(lengte))) == nil, "lengte \(lengte)")
        }
        // Weerstand van 0 of 3 bytes bestaat niet.
        #expect(Fietsdata(Data([0x61, 0x00, 100, 0])) == nil)
        #expect(Fietsdata(Data([0x61, 0x00, 1, 1, 1, 100, 0])) == nil)
    }

    /// Een stuk uit een groter bericht begint niet bij index 0.
    @Test func leestOokUitEenDeelVanData() {
        let deel = Data([9, 9, 0x41, 0x00, 100, 0]).dropFirst(2)
        #expect(Fietsdata(deel)?.vermogen == 100)
    }

    // MARK: Cycling Power

    @Test func vermogensmeting() {
        // Balans, koppel, wiel en trappers: alles voor de trapstand overslaan.
        let meting = Vermogensmeting(
            Data([0x35, 0x00, 150, 0, 100, 1, 1, 2, 2, 2, 2, 3, 3, 0x10, 0x00, 0x00, 0x04]))
        #expect(meting?.vermogen == 150)
        #expect(meting?.trapstand == .init(omwentelingen: 16, moment: 1024))
        #expect(Vermogensmeting(Data([0x00, 0x00, 90, 0]))?.trapstand == nil)
        #expect(Vermogensmeting(Data([0x20, 0x00, 90, 0, 1])) == nil)
    }

    @Test func cadansUitTrapstanden() {
        var meter = Cadansmeter()
        #expect(meter.cadans(op: .zero) == nil)
        // De tellers lopen over: 65535 wordt 0, en ook het moment begint opnieuw.
        meter.verwerk(.init(omwentelingen: 65535, moment: 65024), op: .seconds(1))
        #expect(meter.cadans(op: .seconds(1)) == nil)
        meter.verwerk(.init(omwentelingen: 1, moment: 1024), op: .seconds(2))
        // 2 omwentelingen in 1536/1024 seconde.
        #expect(meter.cadans(op: .seconds(2)) == 80)
        // Hetzelfde bericht nog een keer is geen nieuwe omwenteling.
        meter.verwerk(.init(omwentelingen: 1, moment: 1024), op: .seconds(3))
        #expect(meter.cadans(op: .seconds(3)) == 80)
        #expect(meter.cadans(op: .seconds(6)) == 0)
    }
}
