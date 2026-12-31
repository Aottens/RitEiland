import Foundation

/// Eén bericht met Heart Rate Measurement.
///
/// Bronnen, allebei van de Bluetooth SIG:
/// - GATT Specification Supplement van 18 december 2026 (GSS) 3.126: de indeling.
/// - Heart Rate Service 1.0 (HRS) 3.1.1: wat de bits betekenen. Een meter
///   stuurt ongeveer 1 bericht per seconde (HRS 3.1.1.5).
public struct Hartslagmeting: Equatable, Sendable {
    public static let dienst = "180D"
    public static let kenmerk = "2A37"

    /// Wat erin staat, in slagen per minuut.
    public let waarde: Int
    /// Voelt de meter de huid? Leeg als hij dat niet kan zeggen.
    public let heeftContact: Bool?

    /// De bruikbare hartslag. Zonder contact is de waarde oud of verzonnen, en
    /// een 0 of een onmogelijk hoog getal is geen meting.
    public var hartslag: Int? {
        heeftContact != false && (1...250).contains(waarde) ? waarde : nil
    }

    /// Leeg als het bericht te kort is. Wat na de hartslag komt (energie en de
    /// tijd tussen slagen) gebruikt de app niet.
    public init?(_ bericht: Data) {
        var lezer = Bytelezer(bericht)
        guard let vlaggen = lezer.uint8() else { return nil }
        // Bit 0: 8 of 16 bits. Dat mag per bericht wisselen (HRS 3.1.1.1.1).
        guard let waarde = vlaggen & 1 == 0 ? lezer.uint8().map(Int.init) : lezer.uint16().map(Int.init)
        else { return nil }
        self.waarde = waarde
        // Bit 2: de meter kan contact voelen. Bit 1: er is contact.
        heeftContact = vlaggen & (1 << 2) == 0 ? nil : vlaggen & (1 << 1) != 0
    }
}
