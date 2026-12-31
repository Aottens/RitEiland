import Foundation

/// Een verzonnen trainer in erg-modus, om zonder fiets te kunnen testen.
///
/// Dit is een eenvoudig model en geen meting van een echte trainer. Hoe snel
/// een Kickr Core reageert, en wat hij na wegvallen onthoudt, is niet bekend.
///
/// Zonder `tijd` loopt de tijd alleen door `verstrijk`. Zo geeft dezelfde
/// test altijd dezelfde uitkomst, ook op een drukke computer. Met `tijd`
/// houdt de trainer zelf een klok bij.
public actor NagebootsteTrainer: Trainer {
    public private(set) var isVerbonden = false
    public private(set) var sessie = 0
    /// Het laatst ontvangen doel. Na wegvallen leeg: de app moet het opnieuw sturen.
    public private(set) var doel: Doelvermogen?

    /// Het doel dat hij krijgt zodra hij weer verbonden is.
    private var openstaand: Doelvermogen?
    private var trapt = true
    private var isBereikbaar = true
    private var vermogen = 0.0
    private let trapcadans: Int
    private let reactietijd: Duration
    private let tijd: (@Sendable () -> Duration)?
    private var bijgewerktTot: Duration

    /// - Parameters:
    ///   - reactietijd: na deze tijd is 63% van het verschil met het doel weg.
    ///   - tijd: geeft de verstreken tijd van een klok.
    public init(
        trapcadans: Int = 88, reactietijd: Duration = .seconds(2),
        tijd: (@Sendable () -> Duration)? = nil
    ) {
        precondition(reactietijd > .zero, "reactietijd moet groter zijn dan 0")
        self.trapcadans = trapcadans
        self.reactietijd = reactietijd
        self.tijd = tijd
        self.bijgewerktTot = tijd?() ?? .zero
    }

    // MARK: Wat de app gebruikt

    public func verbind() throws(Trainerfout) {
        guard isBereikbaar else { throw .onbereikbaar }
        guard !isVerbonden else { return }
        isVerbonden = true
        sessie += 1
        if let openstaand { try stelDoelIn(openstaand) }
    }

    public func stelDoelIn(_ doel: Doelvermogen) throws(Trainerfout) {
        volgKlok()
        guard isVerbonden else { throw .nietVerbonden }
        self.doel = doel
        openstaand = nil
    }

    public func stelDoelInZodraVerbonden(_ doel: Doelvermogen) {
        openstaand = doel
        if isVerbonden { try? stelDoelIn(doel) }
    }

    public func meet() throws(Trainerfout) -> Meting {
        volgKlok()
        guard isVerbonden else { throw .nietVerbonden }
        return Meting(vermogen: Int(vermogen.rounded()), cadans: trapt ? trapcadans : 0)
    }

    // MARK: Wat een test kan laten gebeuren

    public func stopMetTrappen() {
        volgKlok()
        trapt = false
        vermogen = 0
    }

    public func gaTrappen() {
        volgKlok()
        trapt = true
    }

    /// De verbinding valt weg en opnieuw verbinden lukt niet, tot `komTerug`.
    public func valWeg() {
        volgKlok()
        isBereikbaar = false
        isVerbonden = false
        doel = nil
    }

    /// De trainer is weer te vinden. Een test moet nog wel `verbind` aanroepen.
    public func komTerug() {
        isBereikbaar = true
    }

    private func volgKlok() {
        guard let nu = tijd?() else { return }
        verstrijk(nu - bijgewerktTot)
        bijgewerktTot = nu
    }

    /// Laat de tijd in het model verstrijken.
    public func verstrijk(_ duur: Duration) {
        guard trapt else { return }
        let naar = Double(doel?.watt ?? 0)
        vermogen += (naar - vermogen) * (1 - exp(-(duur / reactietijd)))
    }
}
