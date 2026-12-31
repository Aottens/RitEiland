import Foundation

/// Welke knop op het stuur wat doet.
public enum Schakelstap: Equatable, Sendable {
    case zwaarder
    case lichter
}

/// De berichten van een Zwift Click en een Zwift Play.
///
/// Zwift beschrijft ze zelf niet. Dit komt uit openbare beschrijvingen van
/// anderen, met de bronnen in `docs/SHIFTERS.md`. Op een echt apparaat is het
/// nog niet geprobeerd.
public enum Zwiftprotocol {
    public static let dienst = "00000001-19CA-4651-86E5-FA29DCDD09D1"
    /// Nieuwere apparaten gebruiken deze dienst, met dezelfde kenmerken.
    public static let nieuweDienst = "FC82"
    /// Hierop meldt het apparaat zijn knoppen.
    public static let knoppen = "00000002-19CA-4651-86E5-FA29DCDD09D1"
    /// Hierop schrijft de app.
    public static let opdracht = "00000003-19CA-4651-86E5-FA29DCDD09D1"
    /// Hierop antwoordt het apparaat.
    public static let antwoord = "00000004-19CA-4651-86E5-FA29DCDD09D1"

    /// Zet de berichten aan, en houdt het apparaat daarna wakker.
    public static let groet = Data("RideOn".utf8)

    /// Wat voor shifter dit is, volgens de uitzending. Leeg als het geen shifter
    /// is die RitEiland kent.
    ///
    /// - Parameter fabrikant: de fabrikantgegevens: 2 bytes voor Zwift, en dan de soort.
    public static func naam(fabrikant: Data) -> String? {
        var lezer = Bytelezer(fabrikant)
        guard lezer.uint16() == 0x094A, let soort = lezer.uint8() else { return nil }
        return switch soort {
        case 2: "Zwift Play rechts"
        case 3: "Zwift Play links"
        case 9: "Zwift Click"
        // Vanaf firmware 2: links en rechts samen op één verbinding.
        case 14: "Zwift Play"
        // De Click v2 is 10 of 11. Die hoort er bewust niet bij.
        default: nil
        }
    }
}

/// Wat het apparaat zegt op `Zwiftprotocol.antwoord`.
public enum Shifterantwoord: Equatable, Sendable {
    /// Het apparaat groet terug: de knoppen werken.
    case groet
    /// Een vraag die alleen de app van Zwift kan beantwoorden.
    case ontgrendelen
    case anders

    public init(_ bericht: Data) {
        if bericht.starts(with: Zwiftprotocol.groet) {
            self = .groet
        } else {
            self = bericht.first == 0xFF ? .ontgrendelen : .anders
        }
    }
}

/// Eén bericht op `Zwiftprotocol.knoppen`.
public enum Knopbericht: Equatable, Sendable {
    /// Wat er nu is ingedrukt. Komt ook steeds opnieuw zolang een knop vast zit.
    case ingedrukt(Set<Schakelstap>)
    /// Accu of een teken van leven. Zegt niets over de knoppen.
    case rust

    /// Leeg als het bericht onbekend of kapot is. Zo telt een kapot bericht
    /// nooit als loslaten.
    public init?(_ bericht: Data) {
        guard let soort = bericht.first else { return nil }
        let inhoud = bericht.dropFirst()
        switch soort {
        case 0x15, 0x19:
            // Een versleuteld bericht kan ook zo beginnen. Dat is geen teken van leven.
            guard Self.velden(inhoud) != nil else { return nil }
            self = .rust
        case 0x37:
            // Veld 1 is plus, veld 2 is min. 0 is ingedrukt, 1 is los.
            guard let velden = Self.velden(inhoud), velden[1] != nil || velden[2] != nil
            else { return nil }
            var ingedrukt: Set<Schakelstap> = []
            if velden[1] == 0 { ingedrukt.insert(.zwaarder) }
            if velden[2] == 0 { ingedrukt.insert(.lichter) }
            self = .ingedrukt(ingedrukt)
        case 0x07:
            // Eén Play-controller. Veld 1 is de kant: 0 is rechts, 1 is links. Veld 7
            // is de schakelknop aan de zijkant. Ook hier is 0 ingedrukt.
            guard let velden = Self.velden(inhoud), let kant = velden[1], kant <= 1,
                let knop = velden[7]
            else { return nil }
            self = .ingedrukt(knop != 0 ? [] : kant == 0 ? [.zwaarder] : [.lichter])
        case 0x23:
            // Alle knoppen van beide kanten, 1 bit per knop. Ook hier is 0 ingedrukt.
            guard let knoppen = Self.velden(inhoud)?[1] else { return nil }
            var ingedrukt: Set<Schakelstap> = []
            // Elke kant heeft 2 bits voor schakelen. Welke een Play gebruikt, is niet zeker.
            if ~knoppen & 0x3000 != 0 { ingedrukt.insert(.zwaarder) }
            if ~knoppen & 0x0300 != 0 { ingedrukt.insert(.lichter) }
            self = .ingedrukt(ingedrukt)
        default: return nil
        }
    }

    /// De getallen uit een protobufbericht, per veldnummer. Leeg als het bericht
    /// niet klopt. De indeling staat op https://protobuf.dev/programming-guides/encoding/
    static func velden(_ inhoud: Data) -> [UInt64: UInt64]? {
        var over = inhoud
        func getal() -> UInt64? {
            var uitkomst: UInt64 = 0
            // Langer dan 10 bytes past niet in 64 bits.
            for plek in 0..<10 {
                guard let byte = over.popFirst() else { return nil }
                uitkomst |= UInt64(byte & 0x7F) << (7 * plek)
                if byte & 0x80 == 0 { return uitkomst }
            }
            return nil
        }
        var velden: [UInt64: UInt64] = [:]
        while !over.isEmpty {
            guard let kop = getal(), kop >> 3 > 0 else { return nil }
            var overslaan: UInt64 = 0
            switch kop & 7 {
            case 0:
                guard let waarde = getal() else { return nil }
                velden[kop >> 3] = waarde
            case 1: overslaan = 8
            case 2:
                guard let lengte = getal() else { return nil }
                overslaan = lengte
            case 5: overslaan = 4
            default: return nil
            }
            guard overslaan <= UInt64(over.count) else { return nil }
            over = over.dropFirst(Int(overslaan))
        }
        return velden
    }
}
