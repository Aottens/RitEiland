import Foundation

/// Een hartslagmeter die verbonden blijft en zijn laatste meting onthoudt.
///
/// Staat los van de rit en de trainer. Lezen kan altijd meteen: wie `hartslag`
/// vraagt, wacht nooit op Bluetooth.
public actor Hartslagmeter {
    public struct Limieten: Sendable {
        /// Zo lang mag aansluiten duren, inclusief zoeken.
        public var aansluiten = Duration.seconds(15)
        /// Wachttijd tussen twee pogingen om te verbinden.
        public var tussenPogingen = Duration.seconds(3)
        /// Een meting die ouder is, telt niet meer. Er komt er ongeveer 1 per
        /// seconde, dus een paar gemiste berichten zijn niet te zien.
        public var meting = Duration.seconds(5)
        public init() {}
    }

    /// De nieuwste toestand, voor één luisteraar.
    public nonisolated let toestanden: AsyncStream<Trainertoestand>
    private let meldToestand: AsyncStream<Trainertoestand>.Continuation

    private let radio: any Apparaatradio
    private let limieten: Limieten
    private let tijd: @Sendable () -> Duration
    private let laatste = Laatste()

    private var wilVerbonden = false
    private var isVerbonden = false
    private var toestand = Trainertoestand.los
    /// Gaat omhoog bij elke stap, zodat een oude wachttijd niets meer doet.
    private var stap = 0

    /// - Parameter tijd: de verstreken tijd van een klok, voor de leeftijd van metingen.
    public init(
        radio: any Apparaatradio, limieten: Limieten = Limieten(),
        tijd: @escaping @Sendable () -> Duration = FtmsTrainer.systeemtijd()
    ) {
        self.radio = radio
        self.limieten = limieten
        self.tijd = tijd
        (toestanden, meldToestand) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        let berichten = radio.berichten
        Task { [weak self] in
            for await bericht in berichten { await self?.verwerk(bericht) }
        }
    }

    deinit { meldToestand.finish() }

    /// Slagen per minuut. Leeg als er geen verse meting is.
    public nonisolated var hartslag: Int? {
        laatste.meting.flatMap { tijd() - $0.op <= limieten.meting ? $0.hartslag : nil }
    }

    /// Verbindt en blijft dat proberen, wat er ook misgaat, tot `verbreek`.
    public func houdVerbonden() {
        guard !wilVerbonden else { return }
        wilVerbonden = true
        probeer()
    }

    public func verbreek() {
        wilVerbonden = false
        stap += 1
        radio.verbreek()
        raakKwijt()
        zet(.los)
    }

    private func probeer() {
        // Een fout blijft staan tot het lukt. Anders knippert de melding.
        if toestand == .los || toestand == .verbonden { zet(.verbinden) }
        radio.sluitAan()
        na(limieten.aansluiten) { $0.mislukt(.onbereikbaar) }
    }

    private func mislukt(_ fout: Trainerfout) {
        guard wilVerbonden, !isVerbonden else { return }
        zet(.fout(fout))
        radio.verbreek()
        na(limieten.tussenPogingen) { $0.probeer() }
    }

    /// Doet dit straks, behalve als er intussen iets anders is gebeurd.
    private func na(_ duur: Duration, _ doe: @escaping @Sendable (isolated Hartslagmeter) -> Void) {
        stap += 1
        let nummer = stap
        Task { [weak self] in
            try? await Task.sleep(for: duur)
            await self?.voerUit(nummer, doe)
        }
    }

    private func voerUit(_ nummer: Int, _ doe: (isolated Hartslagmeter) -> Void) {
        if nummer == stap { doe(self) }
    }

    private func verwerk(_ bericht: Radiobericht) {
        switch bericht {
        case .aangesloten:
            guard wilVerbonden, !isVerbonden else { return }
            stap += 1
            isVerbonden = true
            zet(.verbonden)
        case .mislukt(let fout): mislukt(fout)
        case .verbroken:
            guard isVerbonden else { return }
            raakKwijt()
            if wilVerbonden { probeer() }
        case .hartslagmeting(let data):
            guard isVerbonden, let meting = Hartslagmeting(data) else { return }
            // Zegt de meter dat hij niets voelt, dan telt de vorige ook niet meer.
            laatste.meting = meting.hartslag.map { ($0, tijd()) }
        case .geschreven, .nietGeschreven, .antwoord, .status, .fietsdata, .vermogensmeting, .knoppen:
            break
        }
    }

    private func raakKwijt() {
        isVerbonden = false
        laatste.meting = nil
    }

    private func zet(_ nieuw: Trainertoestand) {
        guard toestand != nieuw else { return }
        toestand = nieuw
        meldToestand.yield(nieuw)
    }
}

/// Met een slot erop, zodat lezen niet op de actor hoeft te wachten.
private final class Laatste: @unchecked Sendable {
    private let slot = NSLock()
    private var bewaard: (hartslag: Int, op: Duration)?

    var meting: (hartslag: Int, op: Duration)? {
        get { slot.withLock { bewaard } }
        set { slot.withLock { bewaard = newValue } }
    }
}
