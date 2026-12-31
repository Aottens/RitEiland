import Foundation
import RitEilandKern
import Testing
import TrainerBluetooth

/// Zonder de app eromheen gaat Bluetooth nooit open. Anders zou `./check`
/// een vraag van macOS oproepen, of door macOS worden gestopt.
@Suite(.timeLimit(.minutes(1))) struct TrainerBluetoothTests {
    @Test(arguments: [Apparaatsoort.trainer, .hartslagmeter, .shifter])
    func zoekenOpentGeenBluetooth(soort: Apparaatsoort) async {
        var berichten: [Zoekbericht] = []
        for await bericht in BluetoothZoeker(soort).zoek() { berichten.append(bericht) }
        #expect(berichten == [.mislukt(.geenToestemming)])
    }

    @Test(arguments: [Apparaatsoort.trainer, .hartslagmeter, .shifter])
    func aansluitenOpentGeenBluetooth(soort: Apparaatsoort) async {
        let radio = BluetoothRadio(id: UUID(), soort: soort)
        radio.sluitAan()
        var berichten = radio.berichten.makeAsyncIterator()
        #expect(await berichten.next() == .mislukt(.geenToestemming))
    }

    @Test func schrijvenZonderVerbindingMeldtDat() async {
        let radio = BluetoothRadio(id: UUID())
        radio.schrijf(Traineropdracht.vraagBesturing.bericht)
        var berichten = radio.berichten.makeAsyncIterator()
        #expect(await berichten.next() == .nietGeschreven)
    }
}
