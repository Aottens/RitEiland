import Foundation

/// Vertaalt berichten van en naar een trainer, zonder Bluetooth zelf.
///
/// Bronnen, allebei van de Bluetooth SIG:
/// - Fitness Machine Service 1.0 (FTMS): de opdrachten, antwoorden en statussen.
/// - GATT Specification Supplement van 18 december 2026 (GSS): de indeling van
///   de meetwaardes.
///
/// Alle getallen staan met de laagste byte vooraan (FTMS 1.7).
public enum Ftms {
    public static let dienst = "1826"
    public static let functies = "2ACC"
    public static let fietsdata = "2AD2"
    public static let bediening = "2AD9"
    public static let status = "2ADA"
    /// Cycling Power. Niet van FTMS, maar soms de enige plek met de cadans.
    public static let vermogensdienst = "1818"
    public static let vermogensmeting = "2A63"

    /// Fitness Machine Status: een andere app stuurt nu de trainer (FTMS tabel 4.26).
    static func isBesturingKwijt(_ status: Data) -> Bool { status.first == 0xFF }
}

/// Een opdracht aan de trainer (FTMS tabel 4.15).
///
/// Een doel kan alleen als `Doelvermogen` mee. Zo gaat er nooit een waarde
/// buiten de grenzen naar de trainer.
public enum Traineropdracht: Equatable, Sendable {
    case vraagBesturing
    case doel(Doelvermogen)
    case start

    public var code: UInt8 {
        switch self {
        case .vraagBesturing: 0x00
        case .doel: 0x05
        case .start: 0x07
        }
    }

    public var bericht: Data {
        switch self {
        case .vraagBesturing, .start: Data([code])
        case .doel(let doel):
            // SINT16, in hele watts. Het doel is hoogstens 1000 en past altijd.
            Data([code, UInt8(doel.watt & 0xFF), UInt8(doel.watt >> 8)])
        }
    }
}

/// Het antwoord van de trainer op een opdracht (FTMS tabel 4.23 en 4.24).
public struct Trainerantwoord: Equatable, Sendable {
    public enum Uitkomst: UInt8, Sendable {
        case gelukt = 0x01
        case onbekendeOpdracht = 0x02
        case ongeldigeWaarde = 0x03
        case mislukt = 0x04
        case geenBesturing = 0x05
    }

    /// De opdracht waar dit antwoord bij hoort.
    public let code: UInt8
    public let uitkomst: Uitkomst

    /// Leeg als dit geen geldig antwoord is.
    public init?(_ bericht: Data) {
        var lezer = Bytelezer(bericht)
        guard lezer.uint8() == 0x80, let code = lezer.uint8(),
            let uitkomst = lezer.uint8().flatMap(Uitkomst.init)
        else { return nil }
        self.code = code
        self.uitkomst = uitkomst
    }
}

/// Wat de trainer kan (FTMS 4.3.1).
public struct Trainerfuncties: Equatable, Sendable {
    public let kanDoelVolgen: Bool

    /// Leeg als het bericht te kort is.
    public init?(_ bericht: Data) {
        var lezer = Bytelezer(bericht)
        guard lezer.uint32() != nil, let doelen = lezer.uint32() else { return nil }
        // Bit 3 is Power Target Setting Supported.
        kanDoelVolgen = doelen & (1 << 3) != 0
    }
}

/// Eén bericht met Indoor Bike Data (GSS 3.139).
public struct Fietsdata: Equatable, Sendable {
    public let vermogen: Int?
    /// Omwentelingen per minuut.
    public let cadans: Int?

    /// Leeg als het bericht te kort is voor wat het zegt te bevatten.
    public init?(_ bericht: Data) {
        var lezer = Bytelezer(bericht)
        guard let vlaggen = lezer.uint16() else { return nil }
        func heeft(_ bit: Int) -> Bool { vlaggen & (1 << bit) != 0 }

        // De weerstand is 1 byte, maar was in de oude definitie 2 bytes. Aan de
        // lengte is te zien welke het is.
        var vast = heeft(0) ? 0 : 2
        for (bit, maat) in [
            (1, 2), (2, 2), (3, 2), (4, 3), (6, 2), (7, 2), (8, 5), (9, 1), (10, 1), (11, 2), (12, 2),
        ] where heeft(bit) { vast += maat }
        let weerstand = heeft(5) ? lezer.over - vast : 0
        guard heeft(5) ? (1...2).contains(weerstand) : lezer.over >= vast else { return nil }

        // Bit 0 werkt andersom: 0 betekent dat de snelheid erin staat.
        if !heeft(0) { lezer.slaOver(2) }
        if heeft(1) { lezer.slaOver(2) }
        // FTMS tabel 4.10 draait bit 2 om. Dat is een fout: volgens de tekst van
        // GSS 3.139 staat de cadans erin als het bit 1 is.
        cadans = heeft(2) ? lezer.uint16().map { (Int($0) + 1) / 2 } : nil
        if heeft(3) { lezer.slaOver(2) }
        if heeft(4) { lezer.slaOver(3) }
        lezer.slaOver(weerstand)
        vermogen = heeft(6) ? lezer.sint16().map(Int.init) : nil
    }
}

/// Eén bericht met Cycling Power Measurement (GSS 3.75).
public struct Vermogensmeting: Equatable, Sendable {
    public struct Trapstand: Equatable, Sendable {
        /// Begint na 65535 weer bij 0.
        public let omwentelingen: UInt16
        /// Moment van de laatste omwenteling, in 1/1024 seconde. Begint na 64 seconden weer bij 0.
        public let moment: UInt16
    }

    public let vermogen: Int
    public let trapstand: Trapstand?

    public init?(_ bericht: Data) {
        var lezer = Bytelezer(bericht)
        guard let vlaggen = lezer.uint16(), let vermogen = lezer.sint16() else { return nil }
        self.vermogen = Int(vermogen)
        if vlaggen & (1 << 0) != 0 { lezer.slaOver(1) }
        if vlaggen & (1 << 2) != 0 { lezer.slaOver(2) }
        if vlaggen & (1 << 4) != 0 { lezer.slaOver(6) }
        guard vlaggen & (1 << 5) != 0 else {
            trapstand = nil
            return
        }
        guard let omwentelingen = lezer.uint16(), let moment = lezer.uint16() else { return nil }
        trapstand = Trapstand(omwentelingen: omwentelingen, moment: moment)
    }
}

/// Rekent de cadans uit twee trapstanden na elkaar.
struct Cadansmeter {
    private var vorige: (stand: Vermogensmeting.Trapstand, op: Duration)?
    private var cadans: Int?

    /// Na deze tijd zonder nieuwe omwenteling staan de trappers stil.
    private static let stilNa = Duration.seconds(3)
    /// De klok in het bericht begint na 64 seconden opnieuw.
    private static let teOud = Duration.seconds(60)

    mutating func verwerk(_ stand: Vermogensmeting.Trapstand, op nu: Duration) {
        guard let vorige, nu - vorige.op < Self.teOud else {
            self.vorige = (stand, nu)
            cadans = nil
            return
        }
        let omwentelingen = stand.omwentelingen &- vorige.stand.omwentelingen
        let tijd = stand.moment &- vorige.stand.moment
        guard omwentelingen > 0, tijd > 0 else { return }
        let nieuw = Int((Double(omwentelingen) * 60 * 1024 / Double(tijd)).rounded())
        self.vorige = (stand, nu)
        // Meer dan 250 kan niet: de teller is dan opnieuw begonnen.
        cadans = nieuw <= 250 ? nieuw : nil
    }

    func cadans(op nu: Duration) -> Int? {
        guard let vorige else { return nil }
        return nu - vorige.op > Self.stilNa ? 0 : cadans
    }
}

/// Leest getallen achter elkaar, met de laagste byte vooraan.
private struct Bytelezer {
    private var bytes: ArraySlice<UInt8>

    init(_ data: Data) { bytes = ArraySlice(data) }

    var over: Int { bytes.count }

    mutating func slaOver(_ aantal: Int) { bytes = bytes.dropFirst(aantal) }

    mutating func uint8() -> UInt8? { bytes.popFirst() }

    mutating func uint16() -> UInt16? {
        guard bytes.count >= 2, let laag = uint8(), let hoog = uint8() else { return nil }
        return UInt16(laag) | UInt16(hoog) << 8
    }

    mutating func sint16() -> Int16? { uint16().map(Int16.init(bitPattern:)) }

    mutating func uint32() -> UInt32? {
        guard bytes.count >= 4, let laag = uint16(), let hoog = uint16() else { return nil }
        return UInt32(laag) | UInt32(hoog) << 16
    }
}
