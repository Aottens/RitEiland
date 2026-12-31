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

/// Waarom de rit stilstaat.
public enum Pauzereden: Equatable, Sendable {
    /// De gebruiker koos Pauze. Alleen Verder maakt daar een eind aan.
    case zelf
    case trainerWeg
    case nietGetrapt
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

    /// Zo lang niet trappen zet de rit stil.
    public let pauzeNa: Duration
    /// Zo lang duurt het na een pauze voor het doel weer op het blok zit.
    public let terugIn: Duration

    /// Verschil door schakelen, in watt. Geldt voor alle volgende blokken.
    public private(set) var verschil = 0
    private var stopwatch = Stopwatch<Moment>()

    private var isZelfGepauzeerd = true
    private var isTrainerWeg = false
    private var isNietGetrapt = false
    /// Sinds wanneer elke meting zegt dat er niet wordt getrapt.
    private var stilSinds: Moment?
    /// Er is getrapt sinds het begin of sinds de trainer terug is.
    private var heeftGetrapt = false
    /// Deze trainer geeft echt een cadans. Een 0 kan anders "niet ingevuld" zijn.
    private var kentCadans = false
    private var isNaPauze = false
    /// Het begin van de weg terug van het rustdoel naar het blok.
    private var terugSinds: Moment?

    /// Minder vermogen dan dit telt niet als trappen. Het laagste doel is 40 W.
    private static var trapwatt: Int { 10 }

    public init(
        training: Training, ftp: Int, grenzen: Vermogensgrenzen = .standaard,
        schakelstap: Int = 5, aankondiging: Duration = .seconds(10), rustwatt: Int = 50,
        pauzeNa: Duration = .seconds(3), terugIn: Duration = .seconds(10)
    ) {
        self.training = training
        self.ftp = ftp
        self.grenzen = grenzen
        self.schakelstap = schakelstap
        self.aankondiging = aankondiging
        self.rustdoel = Doelvermogen(rustwatt, grenzen: grenzen)
        self.pauzeNa = pauzeNa
        self.terugIn = terugIn
    }

    public var looptNu: Bool { stopwatch.looptNu }

    /// Leeg als de rit loopt. De eigen keuze gaat voor: die eindigt niet vanzelf.
    public var pauze: Pauzereden? {
        if isZelfGepauzeerd { return .zelf }
        if isTrainerWeg { return .trainerWeg }
        return isNietGetrapt ? .nietGetrapt : nil
    }

    /// Start, of Verder na een eigen pauze. Staat de rit ook om een andere
    /// reden stil, dan blijft hij stilstaan tot die voorbij is.
    public mutating func start(op nu: Moment) {
        isZelfGepauzeerd = false
        werkKlokBij(op: nu)
    }

    public mutating func pauzeer(op nu: Moment) {
        isZelfGepauzeerd = true
        werkKlokBij(op: nu)
    }

    /// Er is geen verbinding. De eerstvolgende meting maakt daar een eind aan.
    public mutating func trainerIsWeg(op nu: Moment) {
        isTrainerWeg = true
        // Of er straks nog wordt getrapt, moet opnieuw blijken.
        heeftGetrapt = false
        // De cadans kan later terugkomen dan het vermogen.
        kentCadans = false
        stilSinds = nil
        werkKlokBij(op: nu)
    }

    /// Kijkt of er wordt getrapt. Zonder gegevens blijft het zoals het was.
    /// Vlak na het verbinden zijn die er nog niet. De rit wacht daar dan op.
    public mutating func verwerk(_ meting: Meting, op nu: Moment) {
        isTrainerWeg = false
        switch trapt(meting) {
        case true?:
            heeftGetrapt = true
            stilSinds = nil
            isNietGetrapt = false
        case false?:
            stilSinds = stilSinds ?? nu
        case nil: break
        }
        // Is er nog niet getrapt, dan hoeft de klok niet eerst te lopen.
        if !heeftGetrapt { isNietGetrapt = true }
        if let stilSinds, stilSinds.duration(to: nu) >= pauzeNa { isNietGetrapt = true }
        werkKlokBij(op: nu)
    }

    /// Leeg als de meting dat niet zegt.
    private mutating func trapt(_ meting: Meting) -> Bool? {
        if let cadans = meting.cadans {
            if cadans > 0 { kentCadans = true }
            // Zonder trappen kan het vliegwiel nog even vermogen geven.
            if kentCadans { return cadans > 0 }
        }
        return meting.vermogen.map { $0 >= Self.trapwatt }
    }

    private mutating func werkKlokBij(op nu: Moment) {
        if pauze != nil {
            stopwatch.pauzeer(op: nu)
            isNaPauze = true
        } else if !stopwatch.looptNu {
            stopwatch.start(op: nu)
            terugSinds = isNaPauze ? nu : nil
        }
    }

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

    /// Wat de trainer nu moet krijgen: in pauze het rustdoel, anders dat van de stand.
    public func doel(op nu: Moment) -> Doelvermogen {
        looptNu ? stand(op: nu).doel : rustdoel
    }

    /// Na een pauze gaat het doel geleidelijk terug naar dat van het blok.
    private func terug(naar doel: Doelvermogen, op nu: Moment) -> Doelvermogen {
        guard looptNu, let terugSinds else { return doel }
        let sinds = terugSinds.duration(to: nu)
        guard sinds < terugIn else { return doel }
        let erbij = Double(doel.watt - rustdoel.watt) * max(0, sinds / terugIn)
        return self.doel(rustdoel.watt + Int(erbij.rounded()))
    }

    /// Het doel in de stand is tijdens een pauze dat van het blok.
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
                doel: terug(
                    naar: doel(blok.watt(ftp: ftp, na: blok.duur - resterend) + verschil),
                    op: nu),
                resterendInBlok: resterend, resterendInRit: training.duur - verstreken,
                volgendDoel: resterend <= aankondiging
                    ? volgend.map { doel($0.watt(ftp: ftp) + verschil) } : nil)
        }
        return Ritstand(
            blok: nil, doel: rustdoel, resterendInBlok: .zero, resterendInRit: .zero,
            volgendDoel: nil)
    }
}
