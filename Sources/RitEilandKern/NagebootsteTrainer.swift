import Foundation

/// Een verzonnen trainer in erg-modus, om zonder fiets te kunnen testen.
///
/// Dit is een eenvoudig model en geen meting van een echte trainer. Hoe snel
/// een Kickr Core reageert, en wat hij na wegvallen onthoudt, is niet bekend.
///
/// De tijd loopt alleen door `verstrijk`. Zo geeft dezelfde test altijd
/// dezelfde uitkomst, ook op een drukke computer.
public actor NagebootsteTrainer: Trainer {
    public private(set) var isVerbonden = false
    /// Het laatst ontvangen doel. Na wegvallen leeg: de app moet het opnieuw sturen.
    public private(set) var doel: Doelvermogen?

    private var trapt = true
    private var isBereikbaar = true
    private var vermogen = 0.0
    private let trapcadans: Int
    private let reactietijd: Duration

    /// - Parameter reactietijd: na deze tijd is 63% van het verschil met het doel weg.
    public init(trapcadans: Int = 88, reactietijd: Duration = .seconds(2)) {
        precondition(reactietijd > .zero, "reactietijd moet groter zijn dan 0")
        self.trapcadans = trapcadans
        self.reactietijd = reactietijd
    }

    // MARK: Wat de app gebruikt

    public func verbind() throws(Trainerfout) {
        guard isBereikbaar else { throw .onbereikbaar }
        isVerbonden = true
    }

    public func stelDoelIn(_ doel: Doelvermogen) throws(Trainerfout) {
        guard isVerbonden else { throw .nietVerbonden }
        self.doel = doel
    }

    public func meet() throws(Trainerfout) -> Meting {
        guard isVerbonden else { throw .nietVerbonden }
        return Meting(vermogen: Int(vermogen.rounded()), cadans: trapt ? trapcadans : 0)
    }

    // MARK: Wat een test kan laten gebeuren

    public func stopMetTrappen() {
        trapt = false
        vermogen = 0
    }

    public func gaTrappen() {
        trapt = true
    }

    /// De verbinding valt weg en opnieuw verbinden lukt niet, tot `komTerug`.
    public func valWeg() {
        isBereikbaar = false
        isVerbonden = false
        doel = nil
    }

    /// De trainer is weer te vinden. De app moet nog wel zelf verbinden.
    public func komTerug() {
        isBereikbaar = true
    }

    /// Laat de tijd in het model verstrijken.
    public func verstrijk(_ duur: Duration) {
        guard trapt else { return }
        let naar = Double(doel?.watt ?? 0)
        vermogen += (naar - vermogen) * (1 - exp(-(duur / reactietijd)))
    }
}
