/// Waar een rit is op één moment.
public struct Ritstand: Equatable, Sendable {
    /// Het nummer van het blok, vanaf 0. Leeg als de training klaar is.
    public let blok: Int?
    public let doel: Doelvermogen
    public let resterendInBlok: Duration
    public let resterendInRit: Duration
    /// Alleen gevuld vlak voor een nieuw blok.
    public let volgendDoel: Doelvermogen?

    public var isKlaar: Bool { blok == nil }
}

/// De trainingsklok: rekent uit welk blok en welk doel er nu gelden.
///
/// Krijgt elk moment van buiten en telt zelf niets. Een gemiste of late
/// aanroep verandert de uitkomst dus niet.
public struct Rit<Moment: InstantProtocol>: Sendable where Moment.Duration == Duration {
    public let training: Training
    public let ftp: Int
    public let grenzen: Vermogensgrenzen
    /// Zo veel watt verandert het doel bij één keer schakelen.
    public let schakelstap: Int
    /// Zo lang van tevoren is het volgende doel bekend.
    public let aankondiging: Duration
    /// Het doel tijdens een pauze en na de laatste seconde.
    public let rustdoel: Doelvermogen

    /// Verschil door schakelen, in watt. Geldt voor alle volgende blokken.
    public private(set) var verschil = 0
    private var stopwatch = Stopwatch<Moment>()

    public init(
        training: Training, ftp: Int, grenzen: Vermogensgrenzen = .standaard,
        schakelstap: Int = 5, aankondiging: Duration = .seconds(10), rustwatt: Int = 50
    ) {
        self.training = training
        self.ftp = ftp
        self.grenzen = grenzen
        self.schakelstap = schakelstap
        self.aankondiging = aankondiging
        self.rustdoel = Doelvermogen(rustwatt, grenzen: grenzen)
    }

    public var looptNu: Bool { stopwatch.looptNu }
    public mutating func start(op nu: Moment) { stopwatch.start(op: nu) }
    public mutating func pauzeer(op nu: Moment) { stopwatch.pauzeer(op: nu) }

    /// Het begin en eind van elk blok. Een opbouw zit daar altijd tussen.
    private var watts: [Int] {
        training.blokken.flatMap { [$0.watt(ftp: ftp), $0.eindwatt(ftp: ftp)] }
    }

    /// Doet niets meer als elk blok al op de hoogste grens zit of erboven.
    public mutating func zwaarder() {
        if watts.contains(where: { $0 + verschil < grenzen.hoogste }) {
            verschil += schakelstap
        }
    }

    /// Doet niets meer als elk blok al op de laagste grens zit of eronder.
    public mutating func lichter() {
        if watts.contains(where: { $0 + verschil > grenzen.laagste }) {
            verschil -= schakelstap
        }
    }

    /// Terug naar het doel van de training zelf.
    public mutating func zetVerschilTerug() { verschil = 0 }

    private func doel(_ watt: Int) -> Doelvermogen { Doelvermogen(watt, grenzen: grenzen) }

    public func stand(op nu: Moment) -> Ritstand {
        let verstreken = stopwatch.verstreken(op: nu)
        var eind = Duration.zero
        for (nummer, blok) in training.blokken.enumerated() {
            eind += blok.duur
            guard verstreken < eind else { continue }
            let resterend = eind - verstreken
            let volgend = training.blokken.dropFirst(nummer + 1).first
            return Ritstand(
                blok: nummer,
                doel: doel(blok.watt(ftp: ftp, na: blok.duur - resterend) + verschil),
                resterendInBlok: resterend, resterendInRit: training.duur - verstreken,
                volgendDoel: resterend <= aankondiging
                    ? volgend.map { doel($0.watt(ftp: ftp) + verschil) } : nil)
        }
        return Ritstand(
            blok: nil, doel: rustdoel, resterendInBlok: .zero, resterendInRit: .zero,
            volgendDoel: nil)
    }
}
