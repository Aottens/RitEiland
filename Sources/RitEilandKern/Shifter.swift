import Foundation

public enum Shiftertoestand: Equatable, Sendable {
    case los
    case verbinden
    /// Verbonden, en het apparaat antwoordt op de app.
    case verbonden
    /// Verbonden, maar er komt niets terug dat de app begrijpt.
    case zwijgt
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
    private let moetWakkerBlijven = Vlag()

    private var wilVerbonden = false
    private var isVerbonden = false
    private var toestand = Shiftertoestand.los
    /// Hoeveel groeten er sinds het verbinden zonder antwoord bleven.
    private var onbeantwoord = 0
    /// Blijft staan als de verbinding wegvalt. Zit de knop daarna nog vast, dan
    /// is dat dezelfde druk.
    private var ingedrukt: Set<Schakelstap> = []
    /// Gaat omhoog bij elke stap, zodat een oude wachttijd niets meer doet.
    private var stap = 0

    public init(radio: any Trainerradio, limieten: Limieten = Limieten()) {
        self.radio = radio
        self.limieten = limieten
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
        // Eén gemiste groet kan toeval zijn.
        if onbeantwoord >= 2 { zet(.zwijgt) }
        if toestand != .verbonden { onbeantwoord += 1 }
        if toestand != .verbonden || moetWakkerBlijven.staat { radio.schrijf(Zwiftprotocol.groet) }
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
            if case .fout = toestand { zet(.verbinden) }
            groet()
        case .mislukt(let fout): mislukt(fout)
        case .verbroken:
            guard isVerbonden else { return }
            isVerbonden = false
            if wilVerbonden { probeer() }
        case .antwoord(let data):
            guard isVerbonden else { return }
            switch Shifterantwoord(data) {
            case .groet: zet(.verbonden)
            case .ontgrendelen:
                stop()
                zet(.ontgrendelen)
            case .anders: break
            }
        case .knoppen(let data):
            guard isVerbonden, let bericht = Knopbericht(data) else { return }
            zet(.verbonden)
            if case .ingedrukt(let nieuw) = bericht { verwerk(nieuw) }
        case .geschreven, .nietGeschreven, .status, .fietsdata, .vermogensmeting, .hartslagmeting:
            break
        }
    }

    /// Alleen van los naar ingedrukt telt.
    private func verwerk(_ nieuw: Set<Schakelstap>) {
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
