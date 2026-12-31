import Foundation
import Proefradio
import Testing

@testable import RitEilandKern

/// Snel opgeven, alleen voor tests waarin de trainer niet antwoordt.
private let kort: FtmsTrainer.Limieten = {
    var limieten = FtmsTrainer.Limieten()
    limieten.aansluiten = .milliseconds(200)
    limieten.opdracht = .milliseconds(100)
    limieten.tussenPogingen = .milliseconds(20)
    return limieten
}()

/// Met de gewone tijd om aan te sluiten, voor een trage computer.
private let kortAntwoord: FtmsTrainer.Limieten = {
    var limieten = kort
    limieten.aansluiten = .seconds(15)
    return limieten
}()

/// Wacht hoogstens 10 seconden.
private func wacht(tot klopt: () async -> Bool) async throws {
    for _ in 0..<1000 {
        if await klopt() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("dit gebeurde niet")
}

@Suite(.timeLimit(.minutes(1))) struct FtmsTrainerTests {
    @Test func vraagtEersBesturingEnStuurtDanHetDoel() async throws {
        let radio = Proefradio()
        let trainer = FtmsTrainer(radio: radio)
        try await trainer.verbind()
        #expect(await trainer.isVerbonden)
        // Alleen verbinden pakt de trainer niet af van een andere app.
        #expect(radio.opdrachten.isEmpty)

        try await trainer.stelDoelIn(Doelvermogen(80))
        try await trainer.stelDoelIn(Doelvermogen(100))
        #expect(radio.opdrachten == [[0x00], [0x07], [0x05, 80, 0], [0x05, 100, 0]])
    }

    /// Een trainer mag er maar één tegelijk krijgen.
    @Test func opdrachtenWachtenOpElkaar() async throws {
        let radio = Proefradio()
        let trainer = FtmsTrainer(radio: radio)
        try await trainer.verbind()
        try await withThrowingTaskGroup { groep in
            for watt in 100..<120 {
                groep.addTask { try await trainer.stelDoelIn(Doelvermogen(watt)) }
            }
            try await groep.waitForAll()
        }
        #expect(radio.opdrachten.filter { $0 == [0x00] }.count == 1)
        #expect(radio.doelen.sorted() == Array(100..<120))
    }

    @Test func zwijgendeTrainerHoudtDeAppNietVast() async throws {
        let radio = Proefradio()
        let trainer = FtmsTrainer(radio: radio, limieten: kortAntwoord)
        try await trainer.verbind()
        radio.gedraagJe(.zwijgt)
        await #expect(throws: Trainerfout.geenAntwoord) {
            try await trainer.stelDoelIn(Doelvermogen(80))
        }
        // Daarna is er weer plek voor een nieuwe opdracht.
        radio.gedraagJe(.gewoon)
        try await wacht { (try? await trainer.stelDoelIn(Doelvermogen(90))) != nil }
        #expect(radio.doelen.last == 90)
    }

    @Test func weigerenEnBesturingKwijt() async throws {
        let radio = Proefradio()
        let trainer = FtmsTrainer(radio: radio)
        try await trainer.verbind()
        radio.gedraagJe(.weigert)
        await #expect(throws: Trainerfout.geweigerd) {
            try await trainer.stelDoelIn(Doelvermogen(80))
        }
        radio.gedraagJe(.gewoon)
        try await trainer.stelDoelIn(Doelvermogen(80))

        let sessie = await trainer.sessie
        radio.neemBesturingAf()
        try await wacht { await trainer.sessie != sessie }
        try await trainer.stelDoelIn(Doelvermogen(100))
        // Er is opnieuw om de besturing gevraagd.
        #expect(radio.opdrachten.suffix(3) == [[0x00], [0x07], [0x05, 100, 0]])
    }

    @Test func zonderStartKrijgtDeTrainerTochHetDoel() async throws {
        let radio = Proefradio()
        let trainer = FtmsTrainer(radio: radio)
        try await trainer.verbind()
        radio.gedraagJe(.zonderStart)
        try await trainer.stelDoelIn(Doelvermogen(80))
        #expect(radio.doelen == [80])
    }

    /// Het rustdoel mag niet als aangekomen tellen door een antwoord op een ouder doel.
    @Test func eenLaatAntwoordBevestigtGeenAnderDoel() async throws {
        let radio = Proefradio()
        let trainer = FtmsTrainer(radio: radio)
        try await trainer.verbind()
        try await trainer.stelDoelIn(Doelvermogen(140))
        radio.gedraagJe(.neemtNietAan)
        await #expect(throws: Trainerfout.geweigerd) {
            try await trainer.stelDoelIn(Doelvermogen(50))
        }
        radio.gedraagJe(.gewoon)
        try await trainer.stelDoelIn(Doelvermogen(50))
        // Na een mislukt doel vraagt de app opnieuw om de besturing.
        #expect(radio.opdrachten.suffix(3) == [[0x00], [0x07], [0x05, 50, 0]])
    }

    /// "Mislukt" op Start betekent dat de trainer al gestart was.
    @Test func alGestartIsGeenFout() async throws {
        let (berichten, meld) = AsyncStream<Radiobericht>.makeStream()
        struct Radio: Trainerradio {
            let berichten: AsyncStream<Radiobericht>
            let meld: AsyncStream<Radiobericht>.Continuation
            func sluitAan() { meld.yield(.aangesloten(functies: nil)) }
            func schrijf(_ opdracht: Data) {
                let code = opdracht[0]
                meld.yield(.geschreven)
                // Eerst een oud antwoord op iets anders: dat telt niet.
                meld.yield(.antwoord(Data([0x80, 0x11, 0x04])))
                meld.yield(.antwoord(Data([0x80, code, code == 0x07 ? 0x04 : 0x01])))
            }
            func verbreek() {}
        }
        let trainer = FtmsTrainer(radio: Radio(berichten: berichten, meld: meld))
        try await trainer.verbind()
        try await trainer.stelDoelIn(Doelvermogen(80))
    }

    @Test func verbindtVanzelfOpnieuw() async throws {
        let radio = Proefradio()
        let trainer = FtmsTrainer(radio: radio, limieten: kort)
        await trainer.houdVerbonden()
        try await wacht { await trainer.isVerbonden }
        let sessie = await trainer.sessie
        radio.valWeg()
        try await wacht { await !trainer.isVerbonden }
        await #expect(throws: Trainerfout.nietVerbonden) { try await trainer.meet() }
        // Langer weg dan één poging duurt.
        try await Task.sleep(for: .milliseconds(400))
        radio.komTerug()
        try await wacht { await trainer.isVerbonden }
        #expect(await trainer.sessie > sessie)
        // Liep een poging net af toen hij terugkwam, dan is er nog een keer verbonden.
        #expect(radio.keren >= 2)
    }

    @Test func naVerbrekenVerbindtHijNietMeer() async throws {
        let radio = Proefradio()
        let trainer = FtmsTrainer(radio: radio, limieten: kortAntwoord)
        try await trainer.verbind()
        await trainer.verbreek()
        try await Task.sleep(for: .milliseconds(200))
        #expect(!radio.isAangesloten)
        #expect(await !trainer.isVerbonden)
        #expect(radio.keren == 1)
    }

    @Test func foutenBijVerbinden() async {
        let weg = Proefradio()
        weg.valWeg()
        await #expect(throws: Trainerfout.onbereikbaar) {
            try await FtmsTrainer(radio: weg, limieten: kort).verbind()
        }
        let uit = Proefradio()
        uit.geef(.bluetoothUit)
        await #expect(throws: Trainerfout.bluetoothUit) {
            try await FtmsTrainer(radio: uit).verbind()
        }
        let meter = Proefradio(functies: Proefradio.alleenMeten)
        await #expect(throws: Trainerfout.nietGeschikt) {
            try await FtmsTrainer(radio: meter).verbind()
        }
    }

    /// Stop tijdens het verbinden wacht niet op de tijdslimiet van 15 seconden.
    @Test func annulerenStoptHetWachten() async throws {
        let radio = Proefradio()
        radio.valWeg()
        let trainer = FtmsTrainer(radio: radio)
        let begin = ContinuousClock.now
        let taak = Task { try await trainer.verbind() }
        try await Task.sleep(for: .milliseconds(50))
        taak.cancel()
        await #expect(throws: Trainerfout.onbereikbaar) { try await taak.value }
        #expect(begin.duration(to: .now) < .seconds(12))
        await trainer.verbreek()
    }

    @Test func toestandenVoorHetVenster() async throws {
        let radio = Proefradio()
        radio.valWeg()
        let trainer = FtmsTrainer(radio: radio, limieten: kort)
        var toestanden = trainer.toestanden.makeAsyncIterator()
        await trainer.houdVerbonden()
        var gezien = await toestanden.next()
        while gezien != .fout(.onbereikbaar) { gezien = await toestanden.next() }
        radio.komTerug()
        while gezien != .verbonden { gezien = await toestanden.next() }
        await trainer.verbreek()
        while gezien != .los { gezien = await toestanden.next() }
    }

    // MARK: Meten

    private func verbonden(tijd: @escaping @Sendable () -> Duration) async throws -> FtmsTrainer {
        let trainer = FtmsTrainer(radio: Proefradio(), tijd: tijd)
        try await trainer.verbind()
        return trainer
    }

    @Test func oudeMetingTeltNietMeer() async throws {
        let klok = Sprongklok()
        let trainer = try await verbonden { klok.sindsBegin }
        #expect(try await trainer.meet() == Meting(vermogen: nil, cadans: nil))
        await trainer.verwerk(.fietsdata(Data([0x44, 0, 0, 0, 176, 0, 128, 0])))
        #expect(try await trainer.meet() == Meting(vermogen: 128, cadans: 88))
        try await klok.sleep(until: klok.now.advanced(by: .seconds(4)), tolerance: nil)
        #expect(try await trainer.meet() == Meting(vermogen: nil, cadans: nil))
    }

    @Test func cadansKomtAndersUitCyclingPower() async throws {
        let klok = Sprongklok()
        let trainer = try await verbonden { klok.sindsBegin }
        await trainer.verwerk(.vermogensmeting(Data([0x20, 0, 120, 0, 1, 0, 0, 0])))
        try await klok.sleep(until: klok.now.advanced(by: .seconds(1)), tolerance: nil)
        await trainer.verwerk(.vermogensmeting(Data([0x20, 0, 120, 0, 2, 0, 0, 3])))
        #expect(try await trainer.meet() == Meting(vermogen: 120, cadans: 80))
        // FTMS gaat voor, maar een 0 daar kan ook "niet ingevuld" zijn.
        await trainer.verwerk(.fietsdata(Data([0x44, 0, 0, 0, 0, 0, 125, 0])))
        #expect(try await trainer.meet() == Meting(vermogen: 125, cadans: 80))
        await trainer.verwerk(.fietsdata(Data([0x44, 0, 0, 0, 180, 0, 125, 0])))
        #expect(try await trainer.meet() == Meting(vermogen: 125, cadans: 90))
    }
}

// MARK: Een hele rit

/// Geeft de trainer voor elke meting eerst verse fietsdata. Zo hangt de
/// uitkomst niet af van de snelheid van de computer.
private actor MetVerseData: Trainer {
    let trainer: FtmsTrainer
    let radio: Proefradio
    let klok: Sprongklok
    init(_ trainer: FtmsTrainer, _ radio: Proefradio, _ klok: Sprongklok) {
        (self.trainer, self.radio, self.klok) = (trainer, radio, klok)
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
        await trainer.verwerk(.fietsdata(radio.fietsdata(op: klok.sindsBegin)))
        return try await trainer.meet()
    }
}

private actor Testmeter {
    private(set) var test = Trainertest()
    private(set) var laatste: Ritbeeld?
    func verwerk(_ beeld: Ritbeeld) {
        test.verwerk(beeld)
        laatste = beeld
    }
}

@Suite(.timeLimit(.minutes(1))) struct TrainertestTests {
    private func rijd(
        afwijking: Double, ftp: Int = 195, zwaarder: Bool = false
    ) async throws -> ([Trainertest.Uitslag], Proefradio) {
        let klok = Sprongklok()
        let radio = Proefradio(afwijking: afwijking)
        let trainer = FtmsTrainer(radio: radio, tijd: { klok.sindsBegin })
        let speler = Ritspeler(
            rit: Rit(training: Trainertest.training(ftp: ftp), ftp: ftp),
            trainer: MetVerseData(trainer, radio, klok), klok: klok)
        if zwaarder { await speler.zwaarder() }
        let meter = Testmeter()
        try await speler.speel { await meter.verwerk($0) }
        #expect(klok.sindsBegin == .seconds(360))
        #expect(await meter.laatste?.stand.isKlaar == true)
        return (await meter.test.uitslagen, radio)
    }

    /// De test van stap 3, nagebootst: met echte FTMS-berichten van begin tot eind.
    @Test(arguments: [100, 195, 333])
    func eenGoedeTrainerSlaagt(ftp: Int) async throws {
        let (uitslagen, radio) = try await rijd(afwijking: 3, ftp: ftp)
        #expect(uitslagen.map(\.doel) == [80, 100])
        #expect(uitslagen.map(\.gemiddeld) == [83, 103])
        #expect(uitslagen.allSatisfy { $0.isGoed })
        #expect(radio.doelen == [80, 100, 50])
        #expect(radio.opdrachten.prefix(2) == [[0x00], [0x07]])
    }

    @Test func eenAfwijkendeTrainerZakt() async throws {
        let (uitslagen, _) = try await rijd(afwijking: -6)
        #expect(uitslagen.map(\.gemiddeld) == [74, 94])
        #expect(!uitslagen.contains { $0.isGoed })
    }

    @Test func naSchakelenIsErGeenUitslag() async throws {
        let (uitslagen, _) = try await rijd(afwijking: 0, zwaarder: true)
        #expect(uitslagen.map(\.gemiddeld) == [nil, nil])
        #expect(!uitslagen.contains { $0.isGoed })
    }

    @Test func teWeinigMetingenIsNietGoed() {
        var test = Trainertest()
        let rit = Rit<ContinuousClock.Instant>(training: Trainertest.training(ftp: 195), ftp: 195)
        var gestart = rit
        let begin = ContinuousClock.now
        gestart.start(op: begin)
        for seconde in 60..<180 {
            let stand = gestart.stand(op: begin.advanced(by: .seconds(seconde)))
            test.verwerk(
                Ritbeeld(
                    waardes: EilandWaardes(
                        doel: 80, gemeten: seconde < 150 ? 80 : nil, cadans: nil, hartslag: nil,
                        resterend: stand.resterendInBlok),
                    pauze: nil, stand: stand, trainerfout: nil))
        }
        #expect(test.uitslagen[0].gemiddeld == nil)
    }
}
