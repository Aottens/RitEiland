import Foundation
import Proefradio
import Synchronization
import Testing

@testable import RitEilandKern

/// Volgens GSS 3.126 en HRS 3.1.1.
@Suite struct HartslagmetingTests {
    private func lees(_ bytes: UInt8...) -> Hartslagmeting? { Hartslagmeting(Data(bytes)) }

    @Test func achtBits() {
        #expect(lees(0x00, 121)?.waarde == 121)
        #expect(lees(0x00, 121)?.hartslag == 121)
        #expect(lees(0x00, 0xFF)?.waarde == 255)
    }

    @Test func zestienBitsMetDeLaagsteByteEerst() {
        #expect(lees(0x01, 0x79, 0x00)?.hartslag == 121)
        #expect(lees(0x01, 0x2C, 0x01)?.waarde == 300)
    }

    @Test func contact() {
        // Bit 2 uit: de meter kan het niet zeggen, wat er ook in bit 1 staat.
        #expect(lees(0x00, 90)?.heeftContact == nil)
        #expect(lees(0x02, 90)?.heeftContact == nil)
        #expect(lees(0x02, 90)?.hartslag == 90)
        #expect(lees(0x04, 90)?.heeftContact == false)
        #expect(lees(0x04, 90)?.hartslag == nil)
        #expect(lees(0x06, 90)?.heeftContact == true)
        #expect(lees(0x06, 90)?.hartslag == 90)
        #expect(lees(0x05, 90, 0)?.hartslag == nil)
        #expect(lees(0x07, 90, 0)?.hartslag == 90)
    }

    @Test func energieEnSlagtijdenStorenNiet() {
        // Energie 0x0102 en twee slagtijden erachter.
        #expect(lees(0x1E, 140, 0x02, 0x01, 0x00, 0x04, 0x10, 0x04)?.hartslag == 140)
        #expect(lees(0x1F, 140, 0x00, 0x02, 0x01, 0x00, 0x04)?.hartslag == 140)
    }

    @Test func onmogelijkeWaardesTellenNiet() {
        #expect(lees(0x00, 0)?.hartslag == nil)
        #expect(lees(0x00, 250)?.hartslag == 250)
        #expect(lees(0x00, 251)?.hartslag == nil)
        #expect(lees(0x01, 0xFF, 0xFF)?.hartslag == nil)
    }

    @Test func teKortIsGeenMeting() {
        #expect(Hartslagmeting(Data()) == nil)
        #expect(lees(0x00) == nil)
        #expect(lees(0x01, 121) == nil)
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

private let kort: Hartslagmeter.Limieten = {
    var limieten = Hartslagmeter.Limieten()
    limieten.aansluiten = .milliseconds(200)
    limieten.tussenPogingen = .milliseconds(20)
    return limieten
}()

@Suite(.timeLimit(.minutes(1))) struct HartslagmeterTests {
    private final class Tijd: Sendable {
        private let nu = Mutex(Duration.zero)
        var stand: Duration { nu.withLock { $0 } }
        func verstrijk(_ duur: Duration) { nu.withLock { $0 += duur } }
    }

    private func verbonden(_ radio: Proefhartslagmeter, _ tijd: Tijd = Tijd()) async throws -> Hartslagmeter {
        let meter = Hartslagmeter(radio: radio, limieten: kort, tijd: { tijd.stand })
        await meter.houdVerbonden()
        // Steeds opnieuw: op een trage computer kan de eerste poging mislukken.
        try await wacht {
            radio.meldHartslag(120)
            return meter.hartslag == 120
        }
        // Berichten komen op volgorde: hierna is er geen meer onderweg.
        radio.meldHartslag(121)
        try await wacht { meter.hartslag == 121 }
        return meter
    }

    @Test func eenOudeMetingTeltNiet() async throws {
        let tijd = Tijd()
        let radio = Proefhartslagmeter()
        let meter = try await verbonden(radio, tijd)
        tijd.verstrijk(.seconds(5))
        #expect(meter.hartslag == 121)
        tijd.verstrijk(.milliseconds(1))
        #expect(meter.hartslag == nil)
        radio.meldHartslag(122)
        try await wacht { meter.hartslag == 122 }
    }

    @Test func zonderContactIsErMeteenGeenHartslag() async throws {
        let radio = Proefhartslagmeter()
        let meter = try await verbonden(radio)
        radio.meldHartslag(121, heeftContact: false)
        try await wacht { meter.hartslag == nil }
        // Een kapot bericht verandert niets.
        radio.meldHartslag(95)
        radio.stuur([0x01, 0x00])
        try await wacht { meter.hartslag == 95 }
    }

    @Test func wegvallenEnTerugkomen() async throws {
        let radio = Proefhartslagmeter()
        let meter = try await verbonden(radio)
        for hartslag in UInt8(130)...132 {
            radio.valWeg()
            try await wacht { meter.hartslag == nil }
            // Langer weg dan één poging duurt.
            let eerder = radio.pogingen
            try await wacht { radio.pogingen > eerder + 2 }
            radio.komTerug()
            try await wacht {
                radio.meldHartslag(hartslag)
                return meter.hartslag == Int(hartslag)
            }
        }
    }

    /// Ook "niet geschikt": een horloge kan het delen even uit hebben staan.
    @Test(arguments: [Trainerfout.bluetoothUit, .geenToestemming, .nietGeschikt, .onbereikbaar])
    func naElkeFoutBlijftHijHetProberen(fout: Trainerfout) async throws {
        let radio = Proefhartslagmeter()
        radio.geef(fout)
        let meter = Hartslagmeter(radio: radio, limieten: kort)
        var toestanden = meter.toestanden.makeAsyncIterator()
        await meter.houdVerbonden()
        while let toestand = await toestanden.next(), toestand != .fout(fout) {}
        try await wacht { radio.pogingen > 3 }
        radio.geef(nil)
        while let toestand = await toestanden.next(), toestand != .verbonden {}
        #expect(radio.isAangesloten)
    }

    @Test func verbreekStopt() async throws {
        let radio = Proefhartslagmeter()
        let meter = try await verbonden(radio)
        await meter.verbreek()
        #expect(meter.hartslag == nil)
        #expect(!radio.isAangesloten)
        let pogingen = radio.pogingen
        try await Task.sleep(for: .milliseconds(150))
        #expect(radio.pogingen == pogingen)
    }

    /// De volgende poging stond al klaar.
    @Test func verbreekStoptOokHetOpnieuwProberen() async throws {
        let radio = Proefhartslagmeter()
        radio.geef(.onbereikbaar)
        let meter = Hartslagmeter(radio: radio, limieten: kort)
        await meter.houdVerbonden()
        try await wacht { radio.pogingen > 2 }
        await meter.verbreek()
        let pogingen = radio.pogingen
        try await Task.sleep(for: .milliseconds(150))
        #expect(radio.pogingen == pogingen)
    }
}

/// Een hele rit, tot en met de gelezen .fit.
@Suite(.timeLimit(.minutes(1))) final class RitMetHartslagTests {
    private let plek = FileManager.default.temporaryDirectory
        .appending(path: "RitMetHartslagTests-\(UUID().uuidString)")

    deinit { try? FileManager.default.removeItem(at: plek) }

    private struct Uitkomst {
        /// Wat er op het eind van elke hele seconde in het eiland stond.
        var hartslagen: [Int?] = []
        var pauzes = 0
        var doelen: Set<Int> = []
        var duur = Duration.zero
        var fit: Fitlezer
    }

    /// 60 seconden 120 W. De meter meldt elke seconde 100 plus het nummer van de
    /// seconde, behalve als hij weg is.
    private func rijd(weg: Range<Int>) async throws -> Uitkomst {
        let klok = Sprongklok()
        let radio = Proefhartslagmeter()
        let meter = Hartslagmeter(radio: radio, limieten: kort, tijd: { klok.sindsBegin })
        if weg.lowerBound == 0 { radio.valWeg() }
        await meter.houdVerbonden()
        let map = Ritmap(plek: plek.appending(path: "ritten"), logplek: plek.appending(path: "log")) { _ in true }
        let training = Training(naam: "Proef", blokken: [Blok(duur: .seconds(60), vermogen: .watt(120))])
        let opname = map.begin(naam: "Proef", isNagebootst: true, tijd: { klok.sindsBegin })
        let speler = Ritspeler(
            rit: Rit(training: training, ftp: 200),
            trainer: NagebootsteTrainer(tijd: { klok.sindsBegin }), klok: klok,
            hartslag: { meter.hartslag })
        let gezien = Mutex<([Int?], Int, Set<Int>)>(([], 0, []))
        try await speler.speel { beeld in
            opname.verwerk(beeld, van: training)
            gezien.withLock {
                if beeld.isPauze { $0.1 += 1 }
                if !beeld.stand.isKlaar { $0.2.insert(beeld.waardes.doel) }
            }
            // Vlak voor de volgende seconde. De rit wacht hierop, dus de klok staat stil.
            guard klok.ms % 1000 == 750 else { return }
            gezien.withLock { $0.0.append(beeld.waardes.hartslag) }
            let seconde = klok.ms / 1000 + 1
            do {
                if seconde == weg.lowerBound { radio.valWeg() }
                if seconde == weg.upperBound { radio.komTerug() }
                if weg.contains(seconde) {
                    try await wacht { meter.hartslag == nil }
                } else {
                    try await wacht {
                        radio.meldHartslag(UInt8(100 + seconde))
                        return meter.hartslag == 100 + seconde
                    }
                }
            } catch { Issue.record(error) }
        }
        let rit = try #require(try await opname.rondAf())
        #expect(rit.isNagebootst)
        let (hartslagen, pauzes, doelen) = gezien.withLock { $0 }
        return Uitkomst(
            hartslagen: hartslagen, pauzes: pauzes, doelen: doelen, duur: klok.sindsBegin,
            fit: try Fitlezer(Data(contentsOf: rit.plek)))
    }

    @Test func deHartslagStaatInHetEilandEnInDeFit() async throws {
        let rit = try await rijd(weg: 100..<101)
        let verwacht: [Int?] = [nil] + (101...159).map { $0 }
        #expect(rit.hartslagen == verwacht)
        #expect(rit.fit.metingen.map { $0.getallen[3] } == verwacht)
        #expect(rit.fit.sessie[16] == 130)
        #expect(rit.fit.sessie[17] == 159)
        // De rest is er ook gewoon.
        #expect(rit.fit.metingen.allSatisfy { $0.getallen[4] == 88 && $0.getallen[7] != nil })
        #expect(rit.fit.alle(0).first?.teksten[8] == "RitEiland (nagebootst)")
    }

    /// 20 seconden weg: het veld is leeg, en verder verandert er niets.
    @Test func wegvallendeHartslagStoptDeRitNiet() async throws {
        let rit = try await rijd(weg: 20..<40)
        let verwacht: [Int?] = (0..<60).map { $0 == 0 || (20..<40).contains($0) ? nil : 100 + $0 }
        #expect(rit.hartslagen == verwacht)
        #expect(rit.fit.metingen.map { $0.getallen[3] } == verwacht)
        #expect(rit.pauzes == 0)
        #expect(rit.doelen == [120])
        #expect(rit.duur == .seconds(60))
        #expect(rit.fit.seconden == Array(0..<60))
        #expect(rit.fit.klok == [[0, 0], [4, 60]])
        #expect(rit.fit.metingen.allSatisfy { $0.getallen[4] == 88 && $0.getallen[7] != nil })
    }

    /// Wel gekozen, maar de hele rit niet te vinden.
    @Test func zonderHartslagLooptDeRitGewoon() async throws {
        let rit = try await rijd(weg: 0..<100)
        #expect(rit.hartslagen == Array(repeating: nil, count: 60))
        #expect(rit.duur == .seconds(60))
        #expect(rit.pauzes == 0)
        #expect(rit.fit.metingen.count == 60)
        #expect(rit.fit.metingen.allSatisfy { $0.getallen[3] == nil && $0.getallen[7] != nil })
        #expect(rit.fit.sessie[16] == nil)
        #expect(rit.fit.sessie[17] == nil)
    }
}

extension Sprongklok {
    /// In milliseconden.
    fileprivate var ms: Int { Int(sindsBegin / .milliseconds(1)) }
}
