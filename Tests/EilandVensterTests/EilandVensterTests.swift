import AppKit
import EilandBeeld
import RitEilandKern
import Testing

@testable import EilandVenster

@MainActor
@Suite(.serialized) struct EilandVensterTests {
    private final class Teller {
        var zwaarder = 0
        var naarNul = 0
        var overig = 0
    }

    private func maak() -> (EilandVenster, Eilandstand, Teller) {
        _ = NSApplication.shared
        let teller = Teller()
        let stand = Eilandstand(waardes: .voorbeeld)
        let venster = EilandVenster(
            stand: stand,
            acties: EilandActies(
                lichter: { teller.overig += 1 }, zwaarder: { teller.zwaarder += 1 },
                naarNul: { teller.naarNul += 1 },
                pauzeOfVerder: { teller.overig += 1 }, stop: { teller.overig += 1 }))
        return (venster, stand, teller)
    }

    private func muisbericht(_ soort: NSEvent.EventType, _ paneel: NSPanel) throws -> NSEvent {
        try #require(
            NSEvent.enterExitEvent(
                with: soort, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: paneel.windowNumber, context: nil, eventNumber: 0,
                trackingNumber: 0, userData: nil))
    }

    private func klik(_ paneel: NSPanel, op plek: NSPoint) throws {
        for soort in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let klik = try #require(
                NSEvent.mouseEvent(
                    with: soort, location: plek, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: paneel.windowNumber, context: nil, eventNumber: 0,
                    clickCount: 1, pressure: 1))
            paneel.sendEvent(klik)
        }
    }

    /// Wat macOS met een echte schermvullende app doet, bewijst deze test niet.
    /// Hij bewaakt alleen dat de vensteropties niet per ongeluk veranderen.
    @Test func vensteroptiesVoorBovenSchermvullendeApps() throws {
        let (venster, _, _) = maak()
        let paneel = venster.paneel
        #expect(paneel.styleMask.contains(.nonactivatingPanel))
        #expect(!paneel.canBecomeKey)
        #expect(!paneel.canBecomeMain)
        #expect(paneel.level > .mainMenu)
        #expect(paneel.collectionBehavior.contains([.canJoinAllSpaces, .canJoinAllApplications]))
        #expect(!paneel.canHide)
        #expect(!paneel.hidesOnDeactivate)
        #expect(try #require(paneel.contentView).acceptsFirstMouse(for: nil))
    }

    @Test func laatMuisberichtOpentGeenVerborgenEiland() {
        let (venster, stand, _) = maak()
        venster.toon()
        venster.verberg()
        venster.muis(isErop: true)
        #expect(!stand.isOpen)
    }

    @Test func staatTegenDeBovenrandEnKlaptOmlaagOpen() async throws {
        let (venster, stand, _) = maak()
        venster.toon()
        defer { venster.verberg() }
        let scherm = try #require(venster.paneel.screen)
        let dicht = venster.paneel.frame
        #expect(venster.isZichtbaar)
        #expect(dicht.maxY == scherm.frame.maxY)

        let inhoud = try #require(venster.paneel.contentView)
        #expect(inhoud.trackingAreas.contains {
            $0.options.contains([.mouseEnteredAndExited, .activeAlways])
        })
        inhoud.mouseEntered(with: try muisbericht(.mouseEntered, venster.paneel))
        #expect(stand.isOpen)
        #expect(venster.paneel.frame.maxY == dicht.maxY)
        #expect(venster.paneel.frame.midX == dicht.midX)
        #expect(venster.paneel.frame.height > dicht.height)

        inhoud.mouseExited(with: try muisbericht(.mouseExited, venster.paneel))
        #expect(stand.isOpen)
        try await Task.sleep(for: EilandVenster.wachttijd * 3)
        #expect(!stand.isOpen)
        #expect(venster.paneel.frame == dicht)
    }

    @Test func blijftOpenAlsDeMuisSnelTerugkomt() async throws {
        let (venster, stand, _) = maak()
        venster.toon()
        defer { venster.verberg() }
        venster.muis(isErop: true)
        venster.muis(isErop: false)
        venster.muis(isErop: true)
        try await Task.sleep(for: EilandVenster.wachttijd * 3)
        #expect(stand.isOpen)
    }

    @Test func klikOpZwaarderSchakeltEenKeer() async throws {
        let (venster, _, teller) = maak()
        venster.toon()
        defer { venster.verberg() }
        venster.muis(isErop: true)
        try await Task.sleep(for: .milliseconds(200))

        // De tweede van vijf even brede knoppen, in de onderste strook.
        let maat = venster.paneel.frame.size
        try klik(venster.paneel, op: NSPoint(x: maat.width * 0.3, y: 22))
        try await Task.sleep(for: .milliseconds(200))

        #expect(teller.zwaarder == 1)
        #expect(teller.overig == 0)
        #expect(teller.naarNul == 0)
        #expect(!venster.paneel.isKeyWindow)
    }

    @Test func naarNulWerktAlleenAlsErIsGeschakeld() async throws {
        let (venster, stand, teller) = maak()
        venster.toon()
        defer { venster.verberg() }
        venster.muis(isErop: true)
        try await Task.sleep(for: .milliseconds(200))
        // De middelste knop. Het voorbeeld staat op +10 W.
        let plek = NSPoint(x: venster.paneel.frame.width / 2, y: 22)
        try klik(venster.paneel, op: plek)
        try await Task.sleep(for: .milliseconds(200))
        #expect(teller.naarNul == 1)

        stand.waardes.verschil = 0
        try await Task.sleep(for: .milliseconds(200))
        try klik(venster.paneel, op: plek)
        try await Task.sleep(for: .milliseconds(200))
        #expect(teller.naarNul == 1)
        #expect(teller.zwaarder + teller.overig == 0)
    }
}
