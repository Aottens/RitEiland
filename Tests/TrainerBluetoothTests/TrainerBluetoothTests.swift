import Foundation
import RitEilandKern
import Testing
import TrainerBluetooth

/// Zonder de app eromheen gaat Bluetooth nooit open. Anders zou `./check`
/// een vraag van macOS oproepen, of door macOS worden gestopt.
@Suite(.timeLimit(.minutes(1))) struct TrainerBluetoothTests {
    @Test func zoekenOpentGeenBluetooth() async {
        var berichten: [Zoekbericht] = []
        for await bericht in BluetoothZoeker().zoek() { berichten.append(bericht) }
        #expect(berichten == [.mislukt(.geenToestemming)])
    }

    @Test func aansluitenOpentGeenBluetooth() async {
        let radio = BluetoothRadio(id: UUID())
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
