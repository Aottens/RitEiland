import Foundation
import Proefradio
import Synchronization
import Testing

@testable import RitEilandKern

/// Volgens de bronnen in `docs/SHIFTERS.md`.
@Suite struct ShifterberichtTests {
    private func lees(_ bytes: UInt8...) -> Knopbericht? { Knopbericht(Data(bytes)) }

    @Test func knoppenVanDeClick() {
        #expect(lees(0x37, 0x08, 0x00, 0x10, 0x01) == .ingedrukt([.zwaarder]))
        #expect(lees(0x37, 0x08, 0x01, 0x10, 0x00) == .ingedrukt([.lichter]))
        #expect(lees(0x37, 0x08, 0x00, 0x10, 0x00) == .ingedrukt([.zwaarder, .lichter]))
        #expect(lees(0x37, 0x08, 0x01, 0x10, 0x01) == .ingedrukt([]))
        // Een los stuk van een groter bericht begint niet bij 0.
        #expect(Knopbericht(Data([0, 0x37, 0x08, 0x00, 0x10, 0x01]).dropFirst()) == .ingedrukt([.zwaarder]))
    }

    @Test func eenVeldDatOntbreektIsLos() {
        #expect(lees(0x37, 0x08, 0x00) == .ingedrukt([.zwaarder]))
        #expect(lees(0x37, 0x10, 0x00) == .ingedrukt([.lichter]))
    }

    @Test func onbekendeVeldenStorenNiet() {
        // Veld 3 met tekst, veld 4 met 4 bytes, veld 5 met 8 bytes en veld 6 met een groot getal.
        #expect(
            lees(
                0x37, 0x1A, 0x02, 0x08, 0x01, 0x25, 1, 2, 3, 4, 0x29, 1, 2, 3, 4, 5, 6, 7, 8,
                0x30, 0xFF, 0xFF, 0x03, 0x08, 0x00, 0x10, 0x01) == .ingedrukt([.zwaarder]))
    }

    @Test func accuEnRustZijnGeenKnoppen() {
        #expect(lees(0x15) == .rust)
        #expect(lees(0x19, 0x10, 0x64) == .rust)
        // 55 procent is 0x37, net als de soort van een knopbericht.
        #expect(lees(0x19, 0x10, 0x37) == .rust)
    }

    /// Een kapot bericht mag nooit op loslaten lijken.
    @Test(arguments: [
        [], [0x37], [0x37, 0x08], [0x37, 0x08, 0x80], [0x37, 0x18, 0x00], [0x37, 0x08, 0x00, 0x10],
        [0x37, 0x08, 0x00, 0x1A, 0x05, 0x01], [0x37, 0x08, 0x00, 0x25, 0x01], [0x37, 0x00, 0x00],
        [0x37, 0x0B, 0x00], [0x37, 0x08] + [UInt8](repeating: 0xFF, count: 12),
        [0x37, 0x1A, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x01],
        [0x2A, 0x08, 0x00], [0x23], [0x23, 0x10, 0x00], [0x23, 0x08, 0xFF, 0xFF],
        // Een Play zonder kant, met een onbekende kant, en zonder schakelknop.
        [0x07, 0x38, 0x00], [0x07, 0x08, 0x02, 0x38, 0x00], [0x07, 0x08, 0x00, 0x20, 0x00],
        // Versleuteld: eerst een teller van 4 bytes.
        [0x15, 0, 0, 0, 0x47, 0x71, 0x65, 0xC7, 0x6C], [0x19, 0, 0, 0, 0x6B, 0x8A, 0x9B, 0x28, 0x50],
    ] as [[UInt8]])
    func kapotOfOnbekend(bytes: [UInt8]) { #expect(Knopbericht(Data(bytes)) == nil) }

    @Test func antwoorden() {
        #expect(Zwiftprotocol.groet == Data([0x52, 0x69, 0x64, 0x65, 0x4F, 0x6E]))
        #expect(Shifterantwoord(Zwiftprotocol.groet) == .groet)
        #expect(Shifterantwoord(Zwiftprotocol.groet + [0x01, 0x03]) == .groet)
        #expect(Shifterantwoord(Data([0xFF, 0x03, 0x00])) == .ontgrendelen)
        #expect(Shifterantwoord(Data([0x3C, 0x08])) == .anders)
        #expect(Shifterantwoord(Data()) == .anders)
    }

    /// Het eerste voorbeeld komt van een echte Play: knop A rechts, dus geen schakelknop.
    @Test func eenPlayController() {
        func play(_ kant: UInt8, _ schakelknop: UInt8, hendel: [UInt8] = [0x00]) -> Knopbericht? {
            Knopbericht(Data(
                [0x07, 0x08, kant, 0x10, 1, 0x18, 1, 0x20, 0, 0x28, 1, 0x30, 1, 0x38, schakelknop, 0x40]
                    + hendel + [0x48, 0x00]))
        }
        #expect(play(0, 1) == .ingedrukt([]))
        #expect(play(0, 0) == .ingedrukt([.zwaarder]))
        #expect(play(1, 0) == .ingedrukt([.lichter]))
        #expect(play(1, 1) == .ingedrukt([]))
        // De hendel helemaal opzij is 2 bytes lang.
        #expect(play(0, 0, hendel: [0xBE, 0x01]) == .ingedrukt([.zwaarder]))
        #expect(play(1, 1, hendel: [0xC8, 0x01]) == .ingedrukt([]))
    }

    /// De knoppen zoals anderen ze van een echt apparaat met dit bericht opvingen.
    @Test func beideKantenInEenBericht() {
        func samen(_ tweede: UInt8, eerste: UInt8 = 0xFF) -> Knopbericht? {
            lees(0x23, 0x08, eerste, tweede, 0xFF, 0xFF, 0x0F, 0x1A, 0x04, 0x08, 0x00, 0x10, 0x00)
        }
        #expect(samen(0xFF) == .ingedrukt([]))
        #expect(samen(0xDF) == .ingedrukt([.zwaarder]))
        #expect(samen(0xFD) == .ingedrukt([.lichter]))
        #expect(samen(0xDD) == .ingedrukt([.zwaarder, .lichter]))
        // Bit 9 en bit 13: de tweede schakelplek van elke kant.
        #expect(samen(0xFB) == .ingedrukt([.lichter]))
        #expect(samen(0xBF) == .ingedrukt([.zwaarder]))
        // A, omhoog en Z schakelen niet.
        #expect(samen(0xFF, eerste: 0xEF) == .ingedrukt([]))
        #expect(samen(0xFF, eerste: 0xFD) == .ingedrukt([]))
        #expect(samen(0xFE) == .ingedrukt([]))
    }

    @Test func dezelfdeDrukVanTweeApparatenTeltEenKeer() {
        let (links, rechts) = (UUID(), UUID())
        var filter = Drukfilter()
        func telt(_ stap: Schakelstap, _ van: UUID, _ ms: Int) -> Bool {
            filter.telt(stap, van: van, op: .milliseconds(ms))
        }
        #expect(telt(.zwaarder, links, 0))
        #expect(!telt(.zwaarder, rechts, 90))
        // Snel tikken op hetzelfde apparaat telt gewoon, wie er ook eerst is.
        #expect(!telt(.zwaarder, rechts, 200))
        #expect(telt(.zwaarder, links, 210))
        // De andere kant op is een andere druk.
        #expect(telt(.lichter, rechts, 220))
        #expect(telt(.zwaarder, links, 230))
        #expect(telt(.zwaarder, rechts, 480))
        // Beide knoppen samen, door allebei doorgegeven.
        #expect(telt(.zwaarder, links, 1000))
        #expect(telt(.lichter, links, 1000))
        #expect(!telt(.zwaarder, rechts, 1040))
        #expect(!telt(.lichter, rechts, 1040))
    }

    @Test func bekendeShiftersWordenHerkend() {
        #expect(Zwiftprotocol.naam(fabrikant: Data([0x4A, 0x09, 9, 0x12, 0x34])) == "Zwift Click")
        #expect(Zwiftprotocol.naam(fabrikant: Data([0x4A, 0x09, 2, 0x12, 0x34])) == "Zwift Play rechts")
        #expect(Zwiftprotocol.naam(fabrikant: Data([0x4A, 0x09, 3, 0x12, 0x34])) == "Zwift Play links")
        #expect(Zwiftprotocol.naam(fabrikant: Data([0x4A, 0x09, 14, 0x12, 0x34])) == "Zwift Play")
        // Click v2 rechts en links, en een trainer van Zwift.
        for soort in [UInt8(10), 11, 1] {
            #expect(Zwiftprotocol.naam(fabrikant: Data([0x4A, 0x09, soort, 0x12, 0x34])) == nil)
        }
        #expect(Zwiftprotocol.naam(fabrikant: Data([0x4C, 0x00, 9])) == nil)
        #expect(Zwiftprotocol.naam(fabrikant: Data([0x4A, 0x09])) == nil)
    }
}

/// Wacht hoogstens 10 seconden.
private func wacht(tot klopt: () async -> Bool) async throws {
    for _ in 0..<2000 {
        if await klopt() { return }
        try await Task.sleep(for: .milliseconds(5))
    }
    Issue.record("dit gebeurde niet")
}

private let kort: Shifter.Limieten = {
    var limieten = Shifter.Limieten()
    limieten.aansluiten = .milliseconds(200)
    limieten.tussenPogingen = .milliseconds(20)
    limieten.tussenGroeten = .milliseconds(20)
    return limieten
}()

@Suite(.timeLimit(.minutes(1))) struct ShifterTests {
    /// Onthoudt alles wat een shifter meldt.
    private final class Oor: Sendable {
        private let gehoord = Mutex<([Schakelstap], Shiftertoestand)>(([], .los))
        let shifter: Shifter

        init(_ radio: Proefshifter, _ limieten: Shifter.Limieten = kort) {
            shifter = Shifter(radio: radio, limieten: limieten)
            Task { [weak self, stappen = shifter.stappen] in
                for await stap in stappen { self?.gehoord.withLock { $0.0.append(stap) } }
            }
            Task { [weak self, toestanden = shifter.toestanden] in
                for await toestand in toestanden { self?.gehoord.withLock { $0.1 = toestand } }
            }
        }

        var stappen: [Schakelstap] { gehoord.withLock { $0.0 } }
        var toestand: Shiftertoestand { gehoord.withLock { $0.1 } }
    }

    private func verbonden(
        _ radio: Proefshifter, _ limieten: Shifter.Limieten = kort
    ) async throws -> Oor {
        let oor = Oor(radio, limieten)
        await oor.shifter.houdVerbonden()
        try await wacht { oor.toestand == .verbonden && radio.isGegroet }
        return oor
    }

    @Test func eenDrukIsEenStap() async throws {
        let radio = Proefshifter()
        let oor = try await verbonden(radio)
        #expect(radio.geschreven.first == Data("RideOn".utf8))
        radio.druk(.zwaarder)
        radio.druk(.zwaarder)
        radio.druk(.lichter)
        try await wacht { oor.stappen == [.zwaarder, .zwaarder, .lichter] }
    }

    @Test(arguments: [Proefshifter.Soort.click, .playSamen])
    func vasthoudenIsEenStap(soort: Proefshifter.Soort) async throws {
        let radio = Proefshifter(soort)
        let oor = try await verbonden(radio)
        radio.zet(plus: true)
        for _ in 0..<50 {
            radio.herhaal()
            radio.stuur([0x15])
            // Kapot: telt niet als loslaten.
            radio.stuur([0x37, 0x08])
        }
        // De andere knop erbij is wel een nieuwe druk.
        radio.zet(min: true)
        radio.zet(plus: false, min: false)
        radio.druk(.zwaarder)
        try await wacht { oor.stappen.count >= 3 }
        #expect(oor.stappen == [.zwaarder, .lichter, .zwaarder])
    }

    @Test func wegvallenEnTerugkomen() async throws {
        let radio = Proefshifter()
        let oor = try await verbonden(radio)
        for keer in 1...3 {
            radio.valWeg()
            try await wacht { oor.toestand == .fout(.onbereikbaar) }
            // Langer weg dan één poging duurt.
            let eerder = radio.pogingen
            try await wacht { radio.pogingen > eerder + 2 }
            radio.komTerug()
            try await wacht { oor.toestand == .verbonden && radio.isGegroet }
            radio.druk(.zwaarder)
            try await wacht { oor.stappen.count >= keer }
            #expect(oor.stappen.count == keer)
        }
    }

    /// Valt de verbinding weg terwijl je drukt, dan is dat nog steeds één druk.
    @Test func vastgehoudenTijdensWegvallenIsEenStap() async throws {
        let radio = Proefshifter()
        let oor = try await verbonden(radio)
        radio.zet(plus: true)
        try await wacht { oor.stappen == [.zwaarder] }
        radio.valWeg()
        radio.komTerug()
        try await wacht { radio.isGegroet }
        radio.herhaal()
        radio.zet(plus: false)
        radio.druk(.lichter)
        try await wacht { oor.stappen.count >= 2 }
        #expect(oor.stappen == [.zwaarder, .lichter])
    }

    /// Losgelaten terwijl de verbinding weg was: de volgende druk is een nieuwe.
    @Test func losgelatenTijdensWegvallenTeltDeVolgendeDruk() async throws {
        let radio = Proefshifter()
        var limieten = kort
        limieten.zelfdeDruk = .milliseconds(50)
        let oor = try await verbonden(radio, limieten)
        radio.zet(plus: true)
        try await wacht { oor.stappen == [.zwaarder] }
        radio.valWeg()
        radio.zet(plus: false)
        try await wacht { oor.toestand != .verbonden }
        try await Task.sleep(for: .milliseconds(100))
        radio.komTerug()
        try await wacht { oor.toestand == .verbonden && radio.isGegroet }
        radio.druk(.zwaarder)
        try await wacht { oor.stappen == [.zwaarder, .zwaarder] }
    }

    @Test func onleesbareBerichtenZijnTeZien() async throws {
        let radio = Proefshifter()
        let oor = try await verbonden(radio)
        oor.shifter.houdWakker(true)
        for teller in UInt8(1)...10 { radio.stuur([teller, 0, 0, 0, 0x47, 0x71, 0x65, 0xC7, 0x6C]) }
        try await wacht { oor.toestand == .onleesbaar }
        // Het antwoord op een groet maakt dat niet ineens goed.
        let aantal = radio.geschreven.count
        try await wacht { radio.geschreven.count > aantal + 3 }
        #expect(oor.toestand == .onleesbaar)
        radio.druk(.zwaarder)
        try await wacht { oor.toestand == .verbonden && oor.stappen == [.zwaarder] }
        // Kan hij hem eenmaal lezen, dan is een onbekend bericht geen storing.
        for _ in 0..<20 { radio.stuur([0x2A, 0x08, 0x01]) }
        radio.druk(.lichter)
        try await wacht { oor.stappen.count == 2 }
        #expect(oor.toestand == .verbonden)
    }

    @Test func geenAntwoordIsTeZienEnHerstelt() async throws {
        let radio = Proefshifter()
        radio.gedraagJe(.zwijgt)
        let oor = Oor(radio)
        await oor.shifter.houdVerbonden()
        try await wacht { oor.toestand == .zwijgt }
        #expect(radio.isAangesloten)
        radio.gedraagJe(.gewoon)
        try await wacht { oor.toestand == .verbonden }
        #expect(radio.pogingen == 1)
    }

    @Test func eenVraagOmOntgrendelingStoptTotOpnieuw() async throws {
        let radio = Proefshifter()
        radio.gedraagJe(.wilOntgrendeling)
        let oor = Oor(radio)
        await oor.shifter.houdVerbonden()
        try await wacht { oor.toestand == .ontgrendelen }
        #expect(!radio.isAangesloten)
        try await Task.sleep(for: .milliseconds(300))
        #expect(radio.pogingen == 1)
        #expect(oor.toestand == .ontgrendelen)
        radio.gedraagJe(.gewoon)
        await oor.shifter.houdVerbonden()
        try await wacht { oor.toestand == .verbonden }
    }

    @Test(arguments: [Trainerfout.bluetoothUit, .geenToestemming, .nietGeschikt, .onbereikbaar])
    func naElkeFoutBlijftHijHetProberen(fout: Trainerfout) async throws {
        let radio = Proefshifter()
        radio.geef(fout)
        let oor = Oor(radio)
        await oor.shifter.houdVerbonden()
        try await wacht { oor.toestand == .fout(fout) && radio.pogingen > 3 }
        radio.geef(nil)
        try await wacht { oor.toestand == .verbonden }
    }

    @Test func alleenTijdensEenRitHoudtDeAppHemWakker() async throws {
        let radio = Proefshifter()
        let oor = try await verbonden(radio)
        let aantal = radio.geschreven.count
        try await Task.sleep(for: .milliseconds(150))
        #expect(radio.geschreven.count <= aantal + 1)
        oor.shifter.houdWakker(true)
        try await wacht { radio.geschreven.count > aantal + 4 }
        #expect(Set(radio.geschreven) == [Data("RideOn".utf8)])
        oor.shifter.houdWakker(false)
        oor.shifter.houdWakker(true)
        let straks = radio.geschreven.count
        try await wacht { radio.geschreven.count > straks + 2 }
    }

    @Test func verbreekStopt() async throws {
        let radio = Proefshifter()
        let oor = try await verbonden(radio)
        await oor.shifter.verbreek()
        try await wacht { oor.toestand == .los }
        #expect(!radio.isAangesloten)
        let pogingen = radio.pogingen
        try await Task.sleep(for: .milliseconds(150))
        #expect(radio.pogingen == pogingen)
    }
}
