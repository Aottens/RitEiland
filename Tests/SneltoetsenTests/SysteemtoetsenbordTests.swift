import AppKit
import Carbon.HIToolbox
import Testing

@testable import Sneltoetsen

/// Vraagt macOS echt om een toets, maar drukt er nooit op. Het bericht
/// "ingedrukt" gaat alleen naar dit testprogramma zelf.
///
/// De toetsen hier zijn F18 en F19 met alle hulptoetsen erbij, zodat niemand
/// er iets van merkt en een echte rit op deze Mac geen last heeft.
@MainActor
@Suite(.serialized) struct SysteemtoetsenbordTests {
    private static let alles = controlKey | optionKey | shiftKey | cmdKey
    private let een = Sneltoets(toetscode: kVK_F18, hulptoetsen: alles, naam: "een")
    private let twee = Sneltoets(toetscode: kVK_F19, hulptoetsen: alles, naam: "twee")

    init() { _ = NSApplication.shared }

    /// Geeft dit programma hetzelfde bericht als macOS bij een druk op de toets.
    private func meld(_ nummer: UInt32) throws -> OSStatus {
        var bericht: EventRef?
        #expect(
            CreateEvent(
                nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0,
                EventAttributes(kEventAttributeNone), &bericht) == noErr)
        let gemaakt = try #require(bericht)
        defer { ReleaseEvent(gemaakt) }
        var toets = EventHotKeyID(signature: Systeemtoetsenbord.kenmerk, id: nummer)
        #expect(
            SetEventParameter(
                gemaakt, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &toets)
                == noErr)
        return SendEventToEventTarget(gemaakt, GetApplicationEventTarget())
    }

    @Test func eenBerichtVanMacOSVoertDeJuisteActieEenKeerUit() throws {
        let toetsenbord = Systeemtoetsenbord()
        var gedaan: [String] = []
        #expect(toetsenbord.legVast([een: { gedaan.append("een") }]).isEmpty)
        let eerste = toetsenbord.laatsteNummer
        #expect(try meld(eerste) == noErr)
        #expect(gedaan == ["een"])

        // Opnieuw vastleggen: het oude nummer doet niets meer.
        #expect(toetsenbord.legVast([twee: { gedaan.append("twee") }]).isEmpty)
        #expect(try meld(eerste) != noErr)
        #expect(try meld(toetsenbord.laatsteNummer) == noErr)
        #expect(gedaan == ["een", "twee"])

        toetsenbord.geefVrij()
        #expect(try meld(toetsenbord.laatsteNummer) != noErr)
        #expect(gedaan == ["een", "twee"])
    }

    @Test func eenBezetteToetsKomtTerugEnNaVrijgevenLuktHetWel() {
        let eerste = Systeemtoetsenbord()
        let tweede = Systeemtoetsenbord()
        #expect(eerste.legVast([een: {}]).isEmpty)
        #expect(tweede.legVast([een: {}, twee: {}]) == [een])
        eerste.geefVrij()
        #expect(tweede.legVast([een: {}, twee: {}]).isEmpty)
        tweede.geefVrij()
    }

    /// Anders houdt een vergeten object de toets vast tot de app stopt.
    @Test func eenVerdwenenToetsenbordGeeftZijnToetsenVrij() {
        var weg: Systeemtoetsenbord? = Systeemtoetsenbord()
        #expect(weg?.legVast([een: {}]).isEmpty == true)
        weg = nil
        let nieuw = Systeemtoetsenbord()
        #expect(nieuw.legVast([een: {}]).isEmpty)
        nieuw.geefVrij()
    }

    /// Legt niets vast: alleen de afspraak uit de pitch.
    @Test func deToetsenVoorSchakelen() {
        #expect(Sneltoets.zwaarder.toetscode == UInt32(kVK_UpArrow))
        #expect(Sneltoets.lichter.toetscode == UInt32(kVK_DownArrow))
        #expect(Sneltoets.zwaarder.hulptoetsen == UInt32(controlKey | optionKey))
        #expect(Sneltoets.lichter.hulptoetsen == UInt32(controlKey | optionKey))
    }
}
