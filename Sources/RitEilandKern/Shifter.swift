import Foundation

public enum Shiftertoestand: Equatable, Sendable {
    case los
    case verbinden
    /// Verbonden, en het apparaat antwoordt op de app.
    case verbonden
    /// Verbonden, maar er komt niets terug dat de app begrijpt.
    case zwijgt
    /// Verbonden, maar geen enkel bericht over de knoppen is te lezen.
    case onleesbaar
    /// Het apparaat wil eerst door Zwift ontgrendeld worden. RitEiland probeert
    /// het dan niet meer, tot `houdVerbonden`.
    case ontgrendelen
    case fout(Trainerfout)
}

/// Knoppen op het stuur. Blijft verbonden en meldt elke druk één keer.
///
/// Staat los van de rit en de trainer, net als `Hartslagmeter`: niemand wacht
/// op dit apparaat.
public actor Shifter {
    public struct Limieten: Sendable {
        /// Zo lang mag aansluiten duren, inclusief zoeken.
        public var aansluiten = Duration.seconds(15)
        /// Kort, want een slapende knop is na een druk maar even te vinden.
        public var tussenPogingen = Duration.seconds(1)
        /// Zo vaak gaat de groet opnieuw.
        public var tussenGroeten = Duration.seconds(3)
        /// Valt de verbinding weg terwijl je drukt, en is de knop binnen deze tijd
        /// weer ingedrukt te zien, dan is dat nog dezelfde druk.
        public var zelfdeDruk = Duration.seconds(5)
        public init() {}
    }

    /// De nieuwste toestand, voor één luisteraar.
    public nonisolated let toestanden: AsyncStream<Shiftertoestand>
    private let meldToestand: AsyncStream<Shiftertoestand>.Continuation
    /// Eén stap per druk, voor één luisteraar.
    public nonisolated let stappen: AsyncStream<Schakelstap>
    private let meldStap: AsyncStream<Schakelstap>.Continuation

    private let radio: any Trainerradio
    private let limieten: Limieten
    private let tijd: @Sendable () -> Duration
    private let moetWakkerBlijven = Vlag()

    private var wilVerbonden = false
    private var isVerbonden = false
    private var toestand = Shiftertoestand.los
    /// Hoeveel groeten er sinds het verbinden zonder antwoord bleven.
    private var onbeantwoord = 0
    /// Onleesbare berichten sinds het verbinden. Leeg zodra er één wel te lezen was.
    private var onleesbaar: Int? = 0
    /// Blijft staan als de verbinding wegvalt, tot `Limieten.zelfdeDruk`.
    private var ingedrukt: Set<Schakelstap> = []
    /// Gevuld tot het eerste knopbericht na het verbinden.
    private var weggevallenOp: Duration?
    /// Gaat omhoog bij elke stap, zodat een oude wachttijd niets meer doet.
    private var stap = 0

    /// - Parameter tijd: de verstreken tijd van een klok.
    public init(
        radio: any Trainerradio, limieten: Limieten = Limieten(),
        tijd: @escaping @Sendable () -> Duration = FtmsTrainer.systeemtijd()
    ) {
        self.radio = radio
        self.limieten = limieten
        self.tijd = tijd
        (toestanden, meldToestand) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        (stappen, meldStap) = AsyncStream.makeStream()
        let berichten = radio.berichten
        Task { [weak self] in
            for await bericht in berichten { await self?.verwerk(bericht) }
        }
    }

    deinit {
        meldToestand.finish()
        meldStap.finish()
    }

    /// Verbindt en blijft dat proberen tot `verbreek`, of tot het apparaat om
    /// ontgrendeling vraagt.
    public func houdVerbonden() {
        guard !wilVerbonden else { return }
        wilVerbonden = true
        probeer()
    }

    /// Tijdens een rit. Daarbuiten mag de knop gaan slapen, dat spaart zijn batterij.
    /// Wacht niet, zodat snel na elkaar uit en aan altijd in die volgorde gaat.
    public nonisolated func houdWakker(_ aan: Bool) { moetWakkerBlijven.staat = aan }

    public func verbreek() {
        stop()
        zet(.los)
    }

    private func stop() {
        wilVerbonden = false
        stap += 1
        isVerbonden = false
        ingedrukt = []
        weggevallenOp = nil
        radio.verbreek()
    }

    private func probeer() {
        // Een fout blijft staan tot het lukt. Anders knippert de melding.
        if case .fout = toestand {} else { zet(.verbinden) }
        radio.sluitAan()
        na(limieten.aansluiten) { $0.mislukt(.onbereikbaar) }
    }

    private func mislukt(_ fout: Trainerfout) {
        guard wilVerbonden, !isVerbonden else { return }
        zet(.fout(fout))
        radio.verbreek()
        na(limieten.tussenPogingen) { $0.probeer() }
    }

    private func groet() {
        let wachtOpAntwoord = toestand == .verbinden || toestand == .zwijgt
        // Eén gemiste groet kan toeval zijn.
        if wachtOpAntwoord, onbeantwoord >= 2 { zet(.zwijgt) }
        if wachtOpAntwoord { onbeantwoord += 1 }
        if wachtOpAntwoord || moetWakkerBlijven.staat { radio.schrijf(Zwiftprotocol.groet) }
        na(limieten.tussenGroeten) { $0.groet() }
    }

    /// Doet dit straks, behalve als er intussen iets anders is gebeurd.
    private func na(_ duur: Duration, _ doe: @escaping @Sendable (isolated Shifter) -> Void) {
        stap += 1
        let nummer = stap
        Task { [weak self] in
            try? await Task.sleep(for: duur)
            await self?.voerUit(nummer, doe)
        }
    }

    private func voerUit(_ nummer: Int, _ doe: (isolated Shifter) -> Void) {
        if nummer == stap { doe(self) }
    }

    private func verwerk(_ bericht: Radiobericht) {
        switch bericht {
        case .aangesloten:
            guard wilVerbonden, !isVerbonden else { return }
            isVerbonden = true
            onbeantwoord = 0
            onleesbaar = 0
            if case .fout = toestand { zet(.verbinden) }
            groet()
        case .mislukt(let fout): mislukt(fout)
        case .verbroken:
            guard isVerbonden else { return }
            isVerbonden = false
            weggevallenOp = weggevallenOp ?? tijd()
            if wilVerbonden { probeer() }
        case .antwoord(let data):
            guard isVerbonden else { return }
            switch Shifterantwoord(data) {
            case .groet: if toestand != .onleesbaar { zet(.verbonden) }
            case .ontgrendelen:
                stop()
                zet(.ontgrendelen)
            case .anders: break
            }
        case .knoppen(let data):
            guard isVerbonden else { return }
            guard let bericht = Knopbericht(data) else {
                // Een paar onbekende berichten horen erbij, zoals een logregel.
                onleesbaar = onleesbaar.map { $0 + 1 }
                if onleesbaar ?? 0 >= 10 { zet(.onleesbaar) }
                return
            }
            onleesbaar = nil
            zet(.verbonden)
            if case .ingedrukt(let nieuw) = bericht { verwerk(nieuw) }
        case .geschreven, .nietGeschreven, .status, .fietsdata, .vermogensmeting, .hartslagmeting:
            break
        }
    }

    /// Alleen van los naar ingedrukt telt.
    private func verwerk(_ nieuw: Set<Schakelstap>) {
        if let weg = weggevallenOp, tijd() - weg > limieten.zelfdeDruk { ingedrukt = [] }
        weggevallenOp = nil
        for stap in [Schakelstap.zwaarder, .lichter]
        where nieuw.contains(stap) && !ingedrukt.contains(stap) {
            meldStap.yield(stap)
        }
        ingedrukt = nieuw
    }

    private func zet(_ nieuw: Shiftertoestand) {
        guard toestand != nieuw else { return }
        toestand = nieuw
        meldToestand.yield(nieuw)
    }
}

/// Met een slot erop, zodat zetten niet op de actor hoeft te wachten.
private final class Vlag: @unchecked Sendable {
    private let slot = NSLock()
    private var bewaard = false

    var staat: Bool {
        get { slot.withLock { bewaard } }
        set { slot.withLock { bewaard = newValue } }
    }
}
