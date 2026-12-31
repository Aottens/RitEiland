import Foundation
import Synchronization
import Testing

@testable import RitEilandKern

/// Alles in een eigen tijdelijke map: een rit is een persoonlijk gegeven.
@Suite(.timeLimit(.minutes(1))) final class RitopnameTests {
    private let plek = FileManager.default.temporaryDirectory
        .appending(path: "RitopnameTests-\(UUID().uuidString)")
    /// 31 december 2026, 19:15:00 UTC, en 0,4 seconde.
    private let begin = Date(timeIntervalSince1970: 1_798_744_500.4)

    deinit { try? FileManager.default.removeItem(at: plek) }

    private var map: Ritmap {
        Ritmap(plek: plek.appending(path: "ritten"), logplek: plek.appending(path: "log")) { _ in true }
    }

    private func bestanden(_ map: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: map.path)) ?? []).sorted()
    }

    private func log(_ map: Ritmap) throws -> URL {
        let naam = try #require(bestanden(map.logplek).first)
        return map.logplek.appending(path: naam)
    }

    /// Rijdt een training op de nagebootste trainer, met gebeurtenissen op vaste momenten.
    private func rijd(
        _ training: Training, op map: Ritmap, isNagebootst: Bool = false,
        bij gebeurtenis: @escaping @Sendable (
            Int, NagebootsteTrainer, Ritspeler<Sprongklok>, Ritopname
        ) async throws -> Void = { _, _, _, _ in },
        bijFout: @escaping @Sendable (String?) -> Void = { _ in }
    ) async throws -> Ritopname {
        let klok = Sprongklok()
        let trainer = NagebootsteTrainer(tijd: { klok.sindsBegin })
        let speler = Ritspeler(
            rit: Rit(training: training, ftp: 200), trainer: trainer, klok: klok)
        let opname = map.begin(
            naam: training.naam, isNagebootst: isNagebootst, tijd: { klok.sindsBegin },
            nu: { [begin] in begin.addingTimeInterval(klok.sindsBegin / .seconds(1)) },
            bijFout: bijFout)
        try await speler.speel { beeld in
            opname.verwerk(beeld, van: training)
            let ms = Int(klok.sindsBegin / .milliseconds(1))
            if ms % 1000 == 0 { try? await gebeurtenis(ms / 1000, trainer, speler, opname) }
        }
        return opname
    }

    private func training(_ seconden: Int, watt: Int = 120) -> Training {
        Training(naam: "Proef", blokken: [Blok(duur: .seconds(seconden), vermogen: .watt(watt))])
    }

    private func fit(_ rit: BewaardeRit?) throws -> Fitlezer {
        try Fitlezer(Data(contentsOf: try #require(rit).plek))
    }

    // MARK: De inhoud

    @Test func eenHeleRitHeeftDeJuisteDuurVermogenEnCadans() async throws {
        let training = Training(naam: "Uur", blokken: [
            Blok(duur: .seconds(1800), vermogen: .watt(100)),
            Blok(duur: .seconds(1800), vermogen: .watt(160)),
        ])
        let opname = try await rijd(training, op: map)
        let fit = try fit(await opname.rondAf())
        #expect(fit.sessie[2] == 1_798_744_500 - 631_065_600)
        #expect(fit.sessie[7] == 3_600_000)
        #expect(fit.sessie[8] == 3_600_000)
        #expect(fit.sessie[20] == 130)
        #expect(fit.sessie[18] == 88)
        #expect(fit.seconden == Array(0..<3600))
        #expect(fit.klok == [[0, 0], [4, 3600]])
        #expect(fit.metingen[1000].getallen[7] == 100)
        #expect(fit.metingen[3000].getallen[7] == 160)
        #expect(fit.metingen.allSatisfy { $0.getallen[4] == 88 })
        // Elke verplichte soort, en de samenvattingen achteraan.
        #expect(fit.berichten.first?.soort == 0)
        #expect(fit.berichten.suffix(3).map(\.soort) == [19, 18, 34])
        // Het logboek is opgeruimd.
        #expect(bestanden(map.logplek).isEmpty)
    }

    /// 60 seconden rijden, 20 seconden pauze na 20 seconden, en 15 seconden zonder trainer.
    @Test func stilstandTeltNietAlsFietstijd() async throws {
        let opname = try await rijd(training(60), op: map) { seconde, trainer, speler, _ in
            switch seconde {
            case 20, 40: await speler.pauzeOfVerder()
            case 60: await trainer.valWeg()
            case 75:
                await trainer.komTerug()
                try await trainer.verbind()
            default: break
            }
        }
        let fit = try fit(await opname.rondAf())
        #expect(fit.sessie[8] == 60_000)
        #expect(fit.sessie[7] == 95_000)
        #expect(fit.klok == [[0, 0], [4, 20], [0, 40], [4, 60], [0, 75], [4, 95]])
        // Geen enkele meting in stilstand, dus ook geen verzonnen 0 W.
        #expect(fit.seconden.allSatisfy { (0...20).contains($0) || (40...60).contains($0) || $0 >= 75 })
    }

    private func regel(
        _ seconde: Double, gereden: Double? = nil, loopt: Bool = true, vermogen: Int? = 100, cadans: Int? = 90,
        hartslag: Int? = nil
    ) -> Ritverslag.Regel {
        .init(
            ms: Int(seconde * 1000), gereden: Int((gereden ?? seconde) * 1000), loopt: loopt,
            vermogen: vermogen, cadans: cadans, hartslag: hartslag)
    }
    private let kop = Ritverslag.Kop(naam: "Proef", begin: 1_798_744_500, tijdzone: 3600, isNagebootst: false)

    @Test func leegIsIetsAndersDan0() throws {
        let fit = try Fitlezer(try #require(Fit.bestand(Ritverslag(kop: kop, regels: [
            regel(0), regel(1, vermogen: 0, cadans: 0), regel(2, vermogen: nil),
            regel(3, vermogen: nil, cadans: nil), regel(4, vermogen: 70_000, cadans: 300),
            regel(5, vermogen: -5), regel(6, vermogen: nil, cadans: nil, hartslag: 120),
            regel(7, hartslag: 131),
        ]))))
        // Een meting zonder enige waarde mag niet, dus seconde 3 ontbreekt.
        #expect(fit.seconden == [0, 1, 2, 4, 5, 6, 7])
        #expect(fit.metingen.map { $0.getallen[7] } == [100, 0, nil, 65_534, 0, nil, 100])
        #expect(fit.metingen.map { $0.getallen[4] } == [90, 0, 90, 254, 90, nil, 90])
        #expect(fit.metingen.map { $0.getallen[3] } == [nil, nil, nil, nil, nil, 120, 131])
        // Alleen wat gemeten is, telt mee: 125,5 is naar boven afgerond.
        let ronde = try #require(fit.alle(19).first).getallen
        #expect([ronde[15], ronde[16]] == [126, 131])
        #expect([fit.sessie[16], fit.sessie[17]] == [126, 131])
    }

    /// De Mac sliep 10 minuten: er zijn geen regels en de rit stond stil.
    @Test func slapenIsStilstand() throws {
        let fit = try Fitlezer(try #require(Fit.bestand(Ritverslag(kop: kop, regels: [
            regel(0), regel(1), regel(601.2, gereden: 1.2), regel(603, gereden: 3),
        ]))))
        #expect(fit.klok == [[0, 0], [4, 1], [0, 601], [4, 603]])
        #expect(fit.sessie[7] == 603_000)
        #expect(fit.sessie[8] == 3000)
    }

    /// Wachten na de laatste trap hoort niet bij de rit.
    @Test func deRitEindigtBijDeLaatsteGeredenSeconde() throws {
        let fit = try Fitlezer(try #require(Fit.bestand(Ritverslag(kop: kop, regels: [
            regel(0), regel(1), regel(2, loopt: false), regel(300, gereden: 2, loopt: false),
        ]))))
        #expect(fit.sessie[7] == 2000)
        #expect(fit.klok == [[0, 0], [4, 2]])
    }

    /// Met de hand uitgeschreven volgens de beschrijving van Garmin.
    @Test func deBytesKloppenMetDeBeschrijving() throws {
        let bestand = try #require(Fit.bestand(Ritverslag(kop: kop, regels: [
            regel(0, hartslag: 121), regel(1, loopt: false),
        ])))
        let hex = bestand.map { String(format: "%02X", $0) }.joined()
        // Begin: 1798744500 - 631065600 = 1167678900 = 0x45995DB4, laagste byte eerst.
        let lengte = bestand.count - 16
        // Kop: 14 bytes, protocol 2.0, profiel 21225, lengte, ".FIT". Daarna de som.
        #expect(hex.hasPrefix(
            "0E20E952" + String(format: "%02X%02X0000", lengte & 255, lengte >> 8) + "2E464954"))
        let berichten = String(hex.dropFirst(28).dropLast(4))
        let verwacht: [String] = [
                // file_id (0): soort, fabrikant, product, serie, gemaakt op, naam.
                "40 0000 0000 06 000100 010284 020284 03048C 040486 080A07",
                "00 04 FF00 0100 01000000 B45D9945 526974 45696C616E6400",
                // device_info (23): tijd, plaats, fabrikant, product, naam.
                "41 0000 1700 05 FD0486 000102 020284 040284 1B0A07",
                "01 B45D9945 00 FF00 0100 526974 45696C616E6400",
                // event (21): tijd, klok, start.
                "42 0000 1500 03 FD0486 000100 010100",
                "02 B45D9945 00 00",
                // record (20): tijd, hartslag 121, cadans 90, vermogen 100.
                "43 0000 1400 04 FD0486 030102 040102 070284",
                "03 B45D9945 79 5A 6400",
                // event: klok, stop_all.
                "02 B55D9945 00 04",
                // lap (19).
                "44 0000 1300 10 FE0284 FD0486 000100 010100 020486 070486 080486 0F0102 100102 110102 120102 130284 140284 180100 190100 270100",
                "04 0000 B55D9945 09 01 B45D9945 E8030000 E8030000 79 79 5A 5A 6400 6400 07 02 06",
                // session (18).
                "45 0000 1200 12 FE0284 FD0486 000100 010100 020486 070486 080486 050100 060100 100102 110102 120102 130102 140284 150284 190284 1A0284 1C0100",
                "05 0000 B55D9945 08 01 B45D9945 E8030000 E8030000 02 06 79 79 5A 5A 6400 6400 0000 0100 00",
                // activity (34), met de plaatselijke tijd: een uur later.
                "46 0000 2200 07 FD0486 000486 010284 020100 030100 040100 050486",
                "06 B55D9945 E8030000 0100 00 1A 01 C56B9945",
            ]
        #expect(berichten == verwacht.joined().filter { $0 != " " })
    }

    /// De bekende controlewaarde van deze controlesom.
    @Test func controlesom() {
        #expect(Fit.controlesom(Data("123456789".utf8)) == 0xBB3D)
    }

    // MARK: Een crash

    @Test func naEenCrashIsAllesTotDatMomentTeRedden() async throws {
        let map = map
        let na = Ritmap(
            plek: plek.appending(path: "na"), logplek: plek.appending(path: "na-log")) { _ in true }
        let logplek = map.logplek
        let kopie = na.logplek
        let opname = try await rijd(training(60), op: map) { seconde, _, speler, opname in
            if seconde == 10 || seconde == 15 { await speler.pauzeOfVerder() }
            guard seconde == 45 else { return }
            // Zo staat het op schijf als de app nu wegvalt. De wachtrij is dan leeg.
            _ = await opname.isKlaar
            try FileManager.default.copyItem(at: logplek, to: kopie)
        }
        let herstel = na.herstel()
        #expect(herstel.mislukt.isEmpty)
        let fit = try fit(herstel.bewaard.first)
        #expect(fit.klok == [[0, 0], [4, 10], [0, 15], [4, 45]])
        #expect(fit.sessie[8] == 40_000)
        #expect(fit.seconden.last == 45)
        #expect(bestanden(na.logplek).isEmpty)
        // Een tweede start levert niets meer op.
        #expect(na.herstel().bewaard.isEmpty)
        _ = try await opname.rondAf()
    }

    /// De stroom valt weg op elke denkbare plek in het bestand.
    @Test func eenAfgekaptLogboekBlijftLeesbaar() throws {
        var data = Ritverslag.logregel(kop)
        let kopgrootte = data.count
        for seconde in 0..<6 { data += Ritverslag.logregel(regel(Double(seconde))) }
        var meeste = 0
        for lengte in (kopgrootte - 1)...data.count {
            let verslag = try Ritverslag.lees(data.prefix(lengte))
            #expect(verslag.regels.count >= meeste)
            meeste = verslag.regels.count
            // Nullen achteraan komen voor na een stroomstoring.
            guard lengte >= kopgrootte else { continue }
            #expect(try Ritverslag.lees(data.prefix(lengte) + Data(count: 50)).regels.count >= meeste - 1)
        }
        #expect(meeste == 6)
        #expect(throws: Ritverslag.Leesfout.geenKop) { try Ritverslag.lees(Data(data.prefix(20))) }
    }

    /// Zo schreef de app het voordat er een hartslag was.
    @Test func eenOuderLogboekBlijftLeesbaar() throws {
        let tekst = """
            {"begin":1798744500,"isNagebootst":false,"naam":"Proef","tijdzone":3600,"versie":1}
            {"cadans":90,"gereden":0,"loopt":true,"ms":0,"vermogen":100}
            {"cadans":90,"gereden":1000,"loopt":false,"ms":1000,"vermogen":100}

            """
        let verslag = try Ritverslag.lees(Data(tekst.utf8))
        #expect(verslag == Ritverslag(kop: kop, regels: [regel(0), regel(1, loopt: false)]))
    }

    @Test func eenRitDieLooptWordtNietHersteld() async throws {
        let map = map
        let gevonden = Mutex<Int?>(nil)
        let opname = try await rijd(training(20), op: map) { seconde, _, _, opname in
            guard seconde == 10 else { return }
            _ = await opname.isKlaar
            let herstel = map.herstel()
            gevonden.withLock { $0 = herstel.bewaard.count + herstel.mislukt.count }
        }
        #expect(gevonden.withLock { $0 } == 0)
        #expect(try fit(await opname.rondAf()).sessie[8] == 20_000)
    }

    @Test func eenOnleesbaarLogboekKomtMaarEenKeerLangs() throws {
        let map = map
        try FileManager.default.createDirectory(at: map.logplek, withIntermediateDirectories: true)
        try Data("kapot".utf8).write(to: map.logplek.appending(path: "a.ritlog"))
        #expect(map.herstel().mislukt.count == 1)
        #expect(map.herstel().mislukt.isEmpty)
        #expect(bestanden(map.logplek) == ["a.ritlog.onleesbaar"])
    }

    // MARK: Bestanden

    @Test func eenEerdereRitBlijftStaan() throws {
        let map = map
        let eerste = Ritverslag(kop: kop, regels: [regel(0), regel(5)])
        let tweede = Ritverslag(kop: kop, regels: [regel(0), regel(9)])
        let a = try #require(try map.bewaar(eerste))
        let b = try #require(try map.bewaar(tweede))
        #expect(a.plek.lastPathComponent == "2026-12-31 20.15 Proef.fit")
        #expect(b.plek.lastPathComponent == "2026-12-31 20.15 Proef 2.fit")
        #expect(try Data(contentsOf: a.plek) == Fit.bestand(eerste))
        // Dezelfde rit nog een keer, na een crash vlak voor het opruimen.
        #expect(try map.bewaar(tweede) == b)
        #expect(bestanden(map.plek).count == 2)
    }

    @Test func eenNagebootsteRitIsHerkenbaar() async throws {
        let opname = try await rijd(training(5), op: map, isNagebootst: true)
        let rit = try #require(try await opname.rondAf())
        #expect(rit.isNagebootst)
        #expect(rit.plek.lastPathComponent.hasPrefix("NAGEBOOTST "))
        let fit = try fit(rit)
        #expect(fit.alle(0).first?.teksten[8] == "RitEiland (nagebootst)")
        #expect(fit.alle(23).first?.teksten[27] == "RitEiland (nagebootst)")
    }

    @Test func zonderGeredenSecondeKomtErGeenBestand() async throws {
        let map = map
        let nooit = map.begin(naam: "Niets", isNagebootst: false, tijd: { .zero })
        #expect(try await nooit.rondAf() == nil)
        #expect(try map.bewaar(Ritverslag(kop: kop, regels: [regel(0), regel(0.75)])) == nil)
        #expect(bestanden(map.plek).isEmpty)
    }

    /// De map voor het logboek kan niet worden gemaakt: er staat al een bestand.
    @Test func zonderLogboekLooptDeRitDoorEnKomtErTochEenFit() async throws {
        try FileManager.default.createDirectory(at: plek, withIntermediateDirectories: true)
        let logplek = map.logplek
        try Data().write(to: logplek)
        let fouten = Mutex<[String?]>([])
        let opname = try await rijd(training(30), op: map) { seconde, _, _, opname in
            guard seconde == 10 else { return }
            _ = await opname.isKlaar
            try FileManager.default.removeItem(at: logplek)
        } bijFout: { fout in
            fouten.withLock { $0.append(fout) }
        }
        #expect(try fit(await opname.rondAf()).sessie[8] == 30_000)
        // Eén melding, en die gaat weg zodra het weer lukt.
        let gemeld = fouten.withLock { $0 }
        #expect(gemeld.count == 2)
        #expect(gemeld.first != .some(nil))
        #expect(gemeld.last == .some(nil))
    }

    @Test func mislukteFitIsLaterAlsnogTeMaken() async throws {
        let map = map
        try FileManager.default.createDirectory(at: plek, withIntermediateDirectories: true)
        try Data().write(to: map.plek)
        do {
            let opname = try await rijd(training(30), op: map)
            let fout = await #expect(throws: Bewaarfout.self) { try await opname.rondAf() }
            #expect(fout?.staatInLogboek == true)
        }
        // De app is weg, en daarmee het slot.
        #expect(map.herstel().mislukt.count == 1)
        try FileManager.default.removeItem(at: map.plek)
        let herstel = map.herstel()
        #expect(try fit(herstel.bewaard.first).sessie[8] == 30_000)
        #expect(bestanden(map.logplek).isEmpty)
    }

    /// De schijf was de hele rit vol: er is ook geen logboek.
    @Test func zonderLogboekBlijftDeRitInHetGeheugen() async throws {
        let map = map
        try FileManager.default.createDirectory(at: plek, withIntermediateDirectories: true)
        try Data().write(to: map.plek)
        try Data().write(to: map.logplek)
        let opname = try await rijd(training(30), op: map)
        let fout = await #expect(throws: Bewaarfout.self) { try await opname.rondAf() }
        #expect(fout?.staatInLogboek == false)
        try FileManager.default.removeItem(at: map.plek)
        let rit = try await opname.rondAf()
        #expect(try fit(rit).sessie[8] == 30_000)
        // Nog een keer afronden maakt geen tweede bestand.
        #expect(try await opname.rondAf() == rit)
        #expect(bestanden(map.plek).count == 1)
    }

    @Test func beschadigdeMetingenGaanNietStilWeg() throws {
        let map = map
        try FileManager.default.createDirectory(at: map.logplek, withIntermediateDirectories: true)
        try (Ritverslag.logregel(kop) + Data("kapot\nkapot\n".utf8))
            .write(to: map.logplek.appending(path: "a.ritlog"))
        try Data().write(to: map.logplek.appending(path: "leeg.ritlog"))
        #expect(map.herstel().mislukt.count == 1)
        #expect(bestanden(map.logplek) == ["a.ritlog.onleesbaar"])
    }

    /// Met echt vastleggen op de schijf.
    @Test func elkeSecondeStaatMeteenInHetLogboek() async throws {
        let map = Ritmap(plek: plek.appending(path: "ritten"), logplek: plek.appending(path: "log"))
        let logplek = map.logplek
        let regels = Mutex<[Int]>([])
        let opname = try await rijd(training(5), op: map) { _, _, _, opname in
            _ = await opname.isKlaar
            let naam = try FileManager.default.contentsOfDirectory(atPath: logplek.path)[0]
            let verslag = try Ritverslag.lees(Data(contentsOf: logplek.appending(path: naam)))
            regels.withLock { $0.append(verslag.regels.count) }
        }
        #expect(regels.withLock { $0 } == [1, 2, 3, 4, 5, 6])
        #expect(try await opname.rondAf() != nil)
    }
}
