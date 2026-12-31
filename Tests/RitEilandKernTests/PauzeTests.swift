import Proefradio
import Testing

@testable import RitEilandKern

/// De regels voor stilstaan en verdergaan, zonder trainer.
@Suite struct PauzeregelsTests {
    private let begin = ContinuousClock().now
    private func na(_ seconden: Double) -> ContinuousClock.Instant {
        begin.advanced(by: .seconds(seconden))
    }
    private let trapt = Meting(vermogen: 100, cadans: 88)
    private let stil = Meting(vermogen: 0, cadans: 0)
    private let onbekend = Meting(vermogen: nil, cadans: nil)

    /// 60 s 100 W en 60 s 200 W. Er is al getrapt.
    private func rit(
        grenzen: Vermogensgrenzen = .standaard, rustwatt: Int = 50
    ) -> Rit<ContinuousClock.Instant> {
        var rit = Rit<ContinuousClock.Instant>(
            training: Training(naam: "Proef", blokken: [
                Blok(duur: .seconds(60), vermogen: .watt(100)),
                Blok(duur: .seconds(60), vermogen: .watt(200)),
            ]), ftp: 200, grenzen: grenzen, rustwatt: rustwatt)
        rit.start(op: na(0))
        rit.verwerk(trapt, op: na(0))
        return rit
    }

    @Test func na3SecondenStilstaanEnIn10SecondenTerug() {
        var rit = rit()
        rit.zwaarder()
        rit.verwerk(stil, op: na(10))
        rit.verwerk(stil, op: na(12.9))
        #expect(rit.pauze == nil)
        #expect(rit.doel(op: na(12.9)).watt == 105)
        rit.verwerk(stil, op: na(13))
        #expect(rit.pauze == .nietGetrapt)
        #expect(rit.doel(op: na(13)).watt == 50)
        #expect(rit.stand(op: na(500)).resterendInBlok == .seconds(47))

        rit.verwerk(trapt, op: na(500))
        #expect(rit.pauze == nil)
        #expect(rit.stand(op: na(510)).resterendInBlok == .seconds(37))
        #expect([500, 502, 505, 510, 511].map { rit.doel(op: na($0)).watt } == [50, 61, 78, 105, 105])
        #expect(rit.verschil == 5)
    }

    @Test func evenNietTrappenIsGeenPauze() {
        var rit = rit()
        for seconde in 1..<20 {
            rit.verwerk(seconde % 3 == 0 ? trapt : stil, op: na(Double(seconde)))
            #expect(rit.pauze == nil)
        }
    }

    @Test func eenEigenPauzeEindigtNietDoorTeTrappen() {
        var rit = rit()
        rit.zwaarder()
        rit.pauzeer(op: na(10))
        rit.verwerk(stil, op: na(11))
        rit.verwerk(stil, op: na(20))
        rit.trainerIsWeg(op: na(21))
        rit.verwerk(trapt, op: na(22))
        #expect(rit.pauze == .zelf)
        #expect(rit.doel(op: na(100)).watt == 50)
        rit.start(op: na(100))
        #expect(rit.pauze == nil)
        #expect(rit.stand(op: na(100)).resterendInBlok == .seconds(50))
        #expect(rit.doel(op: na(110)).watt == 105)
    }

    /// Verder zonder te trappen: dan wacht de rit op de trappers.
    @Test func verderZonderTeTrappenBlijftStilstaan() {
        var rit = rit()
        rit.pauzeer(op: na(10))
        rit.verwerk(stil, op: na(11))
        rit.verwerk(stil, op: na(20))
        rit.start(op: na(30))
        #expect(rit.pauze == .nietGetrapt)
        rit.verwerk(trapt, op: na(40))
        #expect(rit.looptNu)
    }

    @Test func deKlokBegintPasAlsErWordtGetrapt() {
        var rit = Rit<ContinuousClock.Instant>(
            training: Training(naam: "Proef", blokken: [
                Blok(duur: .seconds(60), vermogen: .watt(100))
            ]), ftp: 200)
        rit.start(op: na(0))
        rit.verwerk(stil, op: na(0))
        #expect(rit.pauze == .nietGetrapt)
        rit.verwerk(trapt, op: na(90))
        #expect(rit.stand(op: na(90)).resterendInBlok == .seconds(60))
        #expect(rit.doel(op: na(95)).watt == 75)
    }

    /// Een 0 bij cadans kan ook "niet ingevuld" zijn.
    @Test(arguments: [nil, 0]) func zonderCadansTeltHetVermogen(cadans: Int?) {
        var rit = Rit<ContinuousClock.Instant>(
            training: Training(naam: "Proef", blokken: [
                Blok(duur: .seconds(60), vermogen: .watt(100))
            ]), ftp: 200)
        rit.start(op: na(0))
        rit.verwerk(Meting(vermogen: 90, cadans: cadans), op: na(0))
        #expect(rit.looptNu)
        rit.verwerk(Meting(vermogen: 3, cadans: cadans), op: na(5))
        rit.verwerk(Meting(vermogen: 0, cadans: cadans), op: na(8))
        #expect(rit.pauze == .nietGetrapt)
        rit.verwerk(Meting(vermogen: 30, cadans: cadans), op: na(20))
        #expect(rit.looptNu)
    }

    @Test func eenUitlopendVliegwielIsGeenTrappen() {
        var rit = rit()
        rit.verwerk(Meting(vermogen: 80, cadans: 0), op: na(10))
        rit.verwerk(Meting(vermogen: 40, cadans: 0), op: na(13))
        #expect(rit.pauze == .nietGetrapt)
    }

    /// Zwijgt een trainer zodra er niet wordt getrapt, dan telt zijn laatste meting.
    @Test func zonderGegevensBlijftHetZoalsHetWas() {
        var rit = rit()
        rit.verwerk(onbekend, op: na(30))
        #expect(rit.looptNu)
        rit.verwerk(stil, op: na(31))
        rit.verwerk(onbekend, op: na(34))
        #expect(rit.pauze == .nietGetrapt)
        rit.verwerk(onbekend, op: na(50))
        #expect(rit.pauze == .nietGetrapt)
    }

    /// Bij Cycling Power komt de cadans pas na twee omwentelingen terug.
    @Test func naHetVerbindenTeltEerstHetVermogen() {
        var rit = rit()
        rit.trainerIsWeg(op: na(10))
        rit.verwerk(onbekend, op: na(20))
        #expect(rit.pauze == .nietGetrapt)
        rit.verwerk(Meting(vermogen: 60, cadans: 0), op: na(21))
        #expect(rit.looptNu)
    }

    @Test func wegvallenVlakVoorEenBlokwissel() {
        var rit = rit()
        rit.verwerk(trapt, op: na(58))
        rit.trainerIsWeg(op: na(58))
        #expect(rit.pauze == .trainerWeg)
        #expect(rit.stand(op: na(300)).blok == 0)
        rit.verwerk(trapt, op: na(300))
        #expect(rit.doel(op: na(301)).watt == 55)
        // De wissel valt in de weg terug: die gaat dan naar het nieuwe blok.
        #expect(rit.stand(op: na(302)).blok == 1)
        #expect(rit.doel(op: na(302)).watt == 80)
        #expect(rit.doel(op: na(310)).watt == 200)
    }

    @Test func meermaalsKortWegvallen() {
        var rit = rit()
        for keer in 1...5 {
            let seconde = Double(keer * 10)
            rit.trainerIsWeg(op: na(seconde))
            #expect(rit.doel(op: na(seconde)).watt == 50)
            rit.verwerk(trapt, op: na(seconde + 2))
            #expect(rit.doel(op: na(seconde + 2)).watt == 50)
        }
        // 60 seconden, waarvan 5 keer 2 seconden weg.
        #expect(rit.stand(op: na(60)).resterendInBlok == .seconds(10))
        #expect(rit.doel(op: na(62)).watt == 100)
    }

    @Test func deWegTerugBlijftBinnenDeGrenzen() {
        for (grenzen, rustwatt) in [
            (Vermogensgrenzen(laagste: 40, hoogste: 120), 0),
            (Vermogensgrenzen(laagste: 40, hoogste: 1000), 5000),
        ] {
            var rit = rit(grenzen: grenzen, rustwatt: rustwatt)
            for _ in 0..<300 { rit.zwaarder() }
            rit.trainerIsWeg(op: na(55))
            rit.verwerk(trapt, op: na(55))
            for tiende in 0...150 {
                let watt = rit.doel(op: na(55 + Double(tiende) / 10)).watt
                #expect((grenzen.laagste...grenzen.hoogste).contains(watt))
            }
        }
    }
}

/// Geeft bij elke meting verse fietsdata, zoals een echte trainer die verbonden is.
private actor FtmsMetVerseData: Trainer {
    let trainer: FtmsTrainer
    let radio: Proefradio
    let klok: Sprongklok
    /// Zo lang zwijgt de trainer na elke verbinding.
    let stilte: Duration
    private var gehoord = (sessie: 0, vanaf: Duration.zero)
    init(
        _ trainer: FtmsTrainer, _ radio: Proefradio, _ klok: Sprongklok, stilte: Duration = .zero
    ) {
        (self.trainer, self.radio, self.klok, self.stilte) = (trainer, radio, klok, stilte)
    }

    var isVerbonden: Bool { get async { await trainer.isVerbonden } }
    var sessie: Int { get async { await trainer.sessie } }
    func verbind() async throws(Trainerfout) { try await trainer.verbind() }
    func stelDoelIn(_ doel: Doelvermogen) async throws(Trainerfout) {
        try await trainer.stelDoelIn(doel)
    }
    func stelDoelInZodraVerbonden(_ doel: Doelvermogen) async {
        await trainer.stelDoelInZodraVerbonden(doel)
    }
    func meet() async throws(Trainerfout) -> Meting {
        let sessie = await trainer.sessie
        if sessie != gehoord.sessie { gehoord = (sessie, klok.sindsBegin + stilte) }
        if radio.isAangesloten, klok.sindsBegin >= gehoord.vanaf {
            await trainer.verwerk(.fietsdata(radio.fietsdata(op: klok.sindsBegin)))
        }
        return try await trainer.meet()
    }
}

/// Een hele rit over FTMS, waarin op vaste momenten iets gebeurt. De klok
/// springt, dus de uitkomst hangt niet af van de snelheid van de computer.
@Suite(.timeLimit(.minutes(1))) struct HerstelTests {
    private struct Opname {
        var beelden: [(op: Double, beeld: Ritbeeld)] = []
        var doelen: [Int] = []
        var duur = Duration.zero

        /// Het laatste beeld op of voor dit moment.
        func op(_ seconde: Double) -> Ritbeeld? { beelden.last { $0.op <= seconde }?.beeld }
    }

    private actor Verloop {
        var opname = Opname()
        var gedaan = 0
        func erbij(_ beeld: Ritbeeld, op: Duration) { opname.beelden.append((op / .seconds(1), beeld)) }
        func volgende(op: Duration, uit momenten: [Double]) -> Int? {
            guard gedaan < momenten.count, op >= .seconds(momenten[gedaan]) else { return nil }
            gedaan += 1
            return gedaan - 1
        }
    }

    private typealias Gebeurtenis = (op: Double, doe: @Sendable (Proefradio, FtmsTrainer) async throws -> Void)

    /// 60 s 100 W, 30 s van 100 naar 160 W, en 30 s 120 W.
    private let training = Training(naam: "Proef", blokken: [
        Blok(duur: .seconds(60), vermogen: .watt(100)),
        Blok(duur: .seconds(30), vermogen: .watt(100), eindvermogen: .watt(160)),
        Blok(duur: .seconds(30), vermogen: .watt(120)),
    ])

    private func rijd(
        geeftCadans: Bool = true, stilte: Duration = .zero, _ gebeurtenissen: [Gebeurtenis]
    ) async throws -> Opname {
        let klok = Sprongklok()
        let radio = Proefradio(geeftCadans: geeftCadans)
        var limieten = FtmsTrainer.Limieten()
        limieten.tussenPogingen = .milliseconds(20)
        let trainer = FtmsTrainer(radio: radio, limieten: limieten, tijd: { klok.sindsBegin })
        let speler = Ritspeler(
            rit: Rit(training: training, ftp: 200),
            trainer: FtmsMetVerseData(trainer, radio, klok, stilte: stilte), klok: klok)
        let verloop = Verloop()
        let momenten = gebeurtenissen.map(\.op)
        try await speler.speel { beeld in
            await verloop.erbij(beeld, op: klok.sindsBegin)
            // De rit wacht hierop, dus de klok staat zolang stil.
            while let nummer = await verloop.volgende(op: klok.sindsBegin, uit: momenten) {
                do { try await gebeurtenissen[nummer].doe(radio, trainer) } catch {
                    Issue.record(error)
                }
            }
        }
        var opname = await verloop.opname
        opname.doelen = radio.doelen
        opname.duur = klok.sindsBegin
        return opname
    }

    private static func wacht(tot klopt: () async -> Bool) async throws {
        for _ in 0..<2000 {
            if await klopt() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        Issue.record("dit gebeurde niet")
    }

    private static let bluetoothUit: @Sendable (Proefradio, FtmsTrainer) async throws -> Void = {
        radio, trainer in
        radio.geef(.bluetoothUit)
        radio.valWeg()
        try await wacht { await !trainer.isVerbonden }
    }
    private static let bluetoothAan: @Sendable (Proefradio, FtmsTrainer) async throws -> Void = {
        radio, trainer in
        radio.geef(nil)
        radio.komTerug()
        try await wacht { await trainer.isVerbonden }
    }

    /// Klaar als, deel 1: stoppen met trappen.
    @Test(arguments: [true, false])
    func stoppenMetTrappenHerstelt(geeftCadans: Bool) async throws {
        let opname = try await rijd(geeftCadans: geeftCadans, [
            (20, { radio, _ in radio.stopMetTrappen() }),
            (40, { radio, _ in radio.gaTrappen() }),
        ])
        #expect(opname.op(23)?.pauze == nil)
        #expect(opname.op(24)?.pauze == .nietGetrapt)
        #expect(opname.op(24)?.waardes.doel == 50)
        #expect(opname.op(39)?.stand.resterendInRit == opname.op(24)?.stand.resterendInRit)
        #expect(opname.op(41.5)?.pauze == nil)
        let halverwege = try #require(opname.op(46)?.waardes.doel)
        #expect((70...85).contains(halverwege))
        #expect(opname.op(52)?.waardes.doel == 100)
        #expect(abs(try #require(opname.op(60)?.waardes.gemeten) - 100) <= 2)
        // Alleen de pauze kwam erbij: ongeveer 17 seconden.
        #expect((.seconds(136)...(.seconds(139))).contains(opname.duur))
        #expect(opname.beelden.last?.beeld.stand.isKlaar == true)
        controleer(opname.doelen)
    }

    /// Klaar als, deel 2: Bluetooth 10 seconden uit. Gewoon, in de opbouw en
    /// vlak voor een blokwissel.
    @Test(arguments: [20.0, 75, 59.5, 89.5])
    func bluetooth10SecondenUitHerstelt(vanaf: Double) async throws {
        let opname = try await rijd([
            (vanaf, Self.bluetoothUit), (vanaf + 10, Self.bluetoothAan),
        ])
        let weg = try #require(opname.op(vanaf + 5))
        #expect(weg.pauze == .trainerWeg)
        #expect(weg.waardes.gemeten == nil)
        #expect(opname.op(vanaf + 9)?.stand.resterendInRit == weg.stand.resterendInRit)
        #expect(opname.op(vanaf + 11)?.pauze == nil)
        // Het doel is opnieuw gestuurd, en het vermogen volgt weer.
        let later = try #require(opname.op(vanaf + 24))
        #expect(abs(try #require(later.waardes.gemeten) - later.waardes.doel) <= 6)
        #expect((.seconds(129)...(.seconds(131))).contains(opname.duur))
        controleer(opname.doelen)
    }

    @Test func meermaalsKortWegvallenHerstelt() async throws {
        let opname = try await rijd([10.0, 14, 18, 22].flatMap {
            [($0, Self.bluetoothUit), ($0 + 1, Self.bluetoothAan)]
        })
        #expect(opname.op(40)?.waardes.doel == 100)
        #expect((.seconds(123)...(.seconds(126))).contains(opname.duur))
        controleer(opname.doelen)
    }

    /// Niet trappen terwijl de trainer weg is: daarna wacht de rit op de trappers.
    @Test(arguments: [0, 2]) func afgestaptTerwijlDeTrainerWegIs(stilte: Int) async throws {
        let opname = try await rijd(stilte: .seconds(stilte), [
            (20, Self.bluetoothUit),
            (25, { radio, _ in radio.stopMetTrappen() }),
            (30, Self.bluetoothAan),
            (50, { radio, _ in radio.gaTrappen() }),
        ])
        #expect(opname.op(31)?.pauze == .nietGetrapt)
        #expect(opname.op(49)?.stand.resterendInRit == opname.op(21)?.stand.resterendInRit)
        #expect(opname.op(65)?.waardes.doel == 100)
    }

    /// Een echte trainer stuurt zijn eerste meting pas even na het verbinden.
    @Test func deRitWachtOpDeEersteMeting() async throws {
        let opname = try await rijd(stilte: .seconds(2), [
            (30, Self.bluetoothUit), (40, Self.bluetoothAan),
        ])
        #expect(opname.doelen.first == 50)
        #expect(opname.op(1.5)?.stand.resterendInRit == .seconds(120))
        #expect(opname.op(41.5)?.stand.resterendInRit == opname.op(31)?.stand.resterendInRit)
        #expect(opname.op(41.5)?.waardes.doel == 50)
        #expect(opname.op(43)?.pauze == nil)
        #expect((.seconds(133)...(.seconds(136))).contains(opname.duur))
        controleer(opname.doelen)
    }

    @Test func wieNogNietTraptKrijgtMeteenHetRustdoel() async throws {
        let klok = Sprongklok()
        let radio = Proefradio()
        radio.stopMetTrappen()
        let trainer = FtmsTrainer(radio: radio, tijd: { klok.sindsBegin })
        let speler = Ritspeler(
            rit: Rit(training: training, ftp: 200),
            trainer: FtmsMetVerseData(trainer, radio, klok), klok: klok)
        try await speler.speel { beeld in
            if klok.sindsBegin == .seconds(20) {
                #expect(beeld.pauze == .nietGetrapt)
                #expect(beeld.stand.resterendInRit == .seconds(120))
                #expect(radio.doelen == [50])
                radio.gaTrappen()
            }
        }
        #expect(radio.doelen.contains(100))
    }

    /// Het laatste doel is altijd het rustdoel, en niets gaat boven het zwaarste blok.
    private func controleer(_ doelen: [Int]) {
        #expect(doelen.last == 50)
        #expect(doelen.allSatisfy { (50...160).contains($0) })
    }
}

/// Het rustdoel van een rit die stopte terwijl de trainer weg was.
@Suite(.timeLimit(.minutes(1))) struct OpenstaandDoelTests {
    private func trainer(_ radio: Proefradio) async throws -> FtmsTrainer {
        var limieten = FtmsTrainer.Limieten()
        limieten.tussenPogingen = .milliseconds(20)
        let trainer = FtmsTrainer(radio: radio, limieten: limieten)
        try await trainer.verbind()
        try await trainer.stelDoelIn(Doelvermogen(140))
        return trainer
    }

    private func wacht(tot klopt: () async -> Bool) async throws {
        for _ in 0..<1000 {
            if await klopt() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        Issue.record("dit gebeurde niet")
    }

    /// Ook als het rustdoel al was aangenomen voordat de trainer wegviel.
    @Test(arguments: [false, true]) func stopTerwijlDeTrainerWegIs(inPauze: Bool) async throws {
        let radio = Proefradio()
        let trainer = try await trainer(radio)
        let speler = Ritspeler(
            rit: Rit(
                training: Training(
                    naam: "Lang", blokken: [Blok(duur: .seconds(600), vermogen: .watt(100))]),
                ftp: 200),
            trainer: trainer, klok: ContinuousClock())
        radio.meldFietsdata(op: .zero)
        try await wacht { (try? await trainer.meet().cadans) == 88 }
        if inPauze { await speler.pauzeOfVerder() }
        let taak = Task { try await speler.speel(stap: .milliseconds(10)) { _ in } }
        try await wacht { radio.doelen.last == (inPauze ? 50 : 100) }
        radio.valWeg()
        try await wacht { await !trainer.isVerbonden }
        let eerder = radio.doelen.count
        taak.cancel()
        try await taak.value
        radio.komTerug()
        await trainer.wachtOpOpenstaandDoel()
        #expect(Array(radio.doelen.dropFirst(eerder)) == [50])
    }

    @Test func wegvallenTijdensHetSturenGaatOpnieuw() async throws {
        let radio = Proefradio()
        let trainer = try await trainer(radio)
        radio.gedraagJe(.zwijgt)
        await trainer.stelDoelInZodraVerbonden(Doelvermogen(50))
        radio.valWeg()
        try await wacht { await !trainer.isVerbonden }
        radio.gedraagJe(.gewoon)
        radio.komTerug()
        await trainer.wachtOpOpenstaandDoel()
        #expect(radio.doelen == [140, 50])
        // Eén keer is genoeg.
        radio.valWeg()
        try await wacht { await !trainer.isVerbonden }
        radio.komTerug()
        try await wacht { await trainer.isVerbonden }
        try await trainer.stelDoelIn(Doelvermogen(90))
        #expect(radio.doelen == [140, 50, 90])
    }

    /// Wat er ook eerst aankomt: het doel van de nieuwe rit is het laatste.
    @Test func eenNieuweRitGaatVoor() async throws {
        let radio = Proefradio()
        let trainer = try await trainer(radio)
        radio.valWeg()
        try await wacht { await !trainer.isVerbonden }
        await trainer.stelDoelInZodraVerbonden(Doelvermogen(50))
        radio.komTerug()
        try await trainer.verbind()
        try await trainer.stelDoelIn(Doelvermogen(120))
        await trainer.wachtOpOpenstaandDoel()
        try await Task.sleep(for: .milliseconds(50))
        #expect(radio.doelen.last == 120)
    }

    @Test func eenWeigeringLaatNiemandWachten() async throws {
        let radio = Proefradio()
        let trainer = try await trainer(radio)
        radio.gedraagJe(.weigert)
        await trainer.stelDoelInZodraVerbonden(Doelvermogen(50))
        await trainer.wachtOpOpenstaandDoel()
        await trainer.wachtOpOpenstaandDoel()
        #expect(radio.doelen == [140])
    }
}
