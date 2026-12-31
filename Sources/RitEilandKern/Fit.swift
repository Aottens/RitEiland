import Foundation

/// Schrijft een rit als .fit-bestand, het bestandsformaat van Garmin.
///
/// Zelf geschreven op basis van de openbare beschrijving op
/// https://developer.garmin.com/fit/protocol/ (indeling van het bestand) en
/// https://developer.garmin.com/fit/file-types/activity/ (welke berichten).
/// De nummers van berichten en velden staan in het FIT-profiel, versie 21.225.
/// Er zit geen code of bestand uit de FIT SDK in.
public enum Fit {
    /// Een FIT-tijd telt vanaf 31 december 1989, 0:00 uur UTC.
    static let tijdbegin = 631_065_600

    /// De hele inhoud van het bestand.
    ///
    /// In stilstand staan er geen metingen in, alleen een stop en een start. Zo
    /// schrijft Garmin het voor, en zo klopt de fietstijd. Is iets niet gemeten,
    /// dan krijgt het veld de waarde "ongeldig" en dus geen 0.
    /// - Returns: leeg als er geen seconde is gereden.
    public static func bestand(_ verslag: Ritverslag) -> Data? {
        let stukken = verslag.stukken
        guard verslag.isGereden, let eerste = stukken.first, let laatste = stukken.last else {
            return nil
        }
        let kop = verslag.kop
        let tijd = { (ms: Int) in Waarde.tijd(kop.begin + ms / 1000 - tijdbegin) }
        let begin = tijd(eerste.begin)
        let eind = tijd(laatste.eind)
        let gereden = verslag.regels.last?.gereden ?? 0
        // Beide klokken worden vlak na elkaar gelezen. De fietstijd is nooit langer.
        let verstreken = max(gereden, laatste.eind - eerste.begin)
        let merk = kop.isNagebootst ? "RitEiland (nagebootst)" : "RitEiland"

        var inhoud = Inhoud()
        inhoud.schrijf(.bestand, [
            (0, .keuze(4)),  // activiteit
            (1, .getal16(255)),  // fabrikant: "in ontwikkeling"
            (2, .getal16(1)),
            (3, .serie(1)),  // vast, zodat er niets over deze Mac in staat
            (4, begin),
            (8, .tekst(merk)),
        ])
        inhoud.schrijf(.apparaat, [
            (253, begin),
            (0, .getal8(0)),  // de maker van dit bestand
            (2, .getal16(255)),
            (4, .getal16(1)),
            (27, .tekst(merk)),
        ])
        for stuk in stukken {
            inhoud.schrijf(.gebeurtenis, [
                (253, tijd(stuk.begin)), (0, .keuze(0)), (1, .keuze(0)),  // klok, start
            ])
            for meting in stuk.metingen
            where meting.vermogen != nil || meting.cadans != nil || meting.hartslag != nil {
                inhoud.schrijf(.meting, [
                    (253, tijd(meting.ms)),
                    (3, .getal8(meting.hartslag)),
                    (4, .getal8(meting.cadans)),
                    (7, .getal16(meting.vermogen)),
                ])
            }
            inhoud.schrijf(.gebeurtenis, [
                (253, tijd(stuk.eind)), (0, .keuze(0)), (1, .keuze(4)),  // klok, stop
            ])
        }

        let metingen = stukken.flatMap(\.metingen)
        let vermogen = Samenvatting(metingen.compactMap(\.vermogen))
        let cadans = Samenvatting(metingen.compactMap(\.cadans))
        let hartslag = Samenvatting(metingen.compactMap(\.hartslag))
        inhoud.schrijf(.ronde, [
            (254, .getal16(0)),
            (253, eind), (0, .keuze(9)), (1, .keuze(1)),  // ronde, stop
            (2, begin), (7, .getal32(verstreken)), (8, .getal32(gereden)),
            (15, .getal8(hartslag.gemiddeld)), (16, .getal8(hartslag.hoogste)),
            (17, .getal8(cadans.gemiddeld)), (18, .getal8(cadans.hoogste)),
            (19, .getal16(vermogen.gemiddeld)), (20, .getal16(vermogen.hoogste)),
            (24, .keuze(7)),  // eind van de rit
            (25, .keuze(2)), (39, .keuze(6)),  // fietsen, binnen
        ])
        inhoud.schrijf(.sessie, [
            (254, .getal16(0)),
            (253, eind), (0, .keuze(8)), (1, .keuze(1)),  // sessie, stop
            (2, begin), (7, .getal32(verstreken)), (8, .getal32(gereden)),
            (5, .keuze(2)), (6, .keuze(6)),  // fietsen, binnen
            (16, .getal8(hartslag.gemiddeld)), (17, .getal8(hartslag.hoogste)),
            (18, .getal8(cadans.gemiddeld)), (19, .getal8(cadans.hoogste)),
            (20, .getal16(vermogen.gemiddeld)), (21, .getal16(vermogen.hoogste)),
            (25, .getal16(0)), (26, .getal16(1)),  // één ronde, de eerste
            (28, .keuze(0)),  // eind van de activiteit
        ])
        inhoud.schrijf(.activiteit, [
            (253, eind), (0, .getal32(gereden)), (1, .getal16(1)),
            (2, .keuze(0)),  // zelf gestart
            (3, .keuze(26)), (4, .keuze(1)),  // activiteit, stop
            (5, .tijd(kop.begin + kop.tijdzone + laatste.eind / 1000 - tijdbegin)),
        ])
        return verpak(inhoud.data)
    }

    // MARK: Bestand

    /// Zet de kop ervoor en de controlesom erachter.
    private static func verpak(_ inhoud: Data) -> Data {
        var bestand = Data([14, 0x20])  // lengte van de kop, protocol 2.0
        bestand.voegToe(UInt16(21_225))
        bestand.voegToe(UInt32(inhoud.count))
        bestand.append(Data(".FIT".utf8))
        bestand.voegToe(controlesom(bestand))
        bestand.append(inhoud)
        bestand.voegToe(controlesom(bestand))
        return bestand
    }

    /// De 16-bits controlesom van FIT: veelterm 0xA001, laagste bit eerst, begin op 0.
    static func controlesom(_ data: Data) -> UInt16 {
        data.reduce(UInt16(0)) { som, byte in
            (0..<8).reduce(som ^ UInt16(byte)) { som, _ in
                som & 1 == 1 ? (som >> 1) ^ 0xA001 : som >> 1
            }
        }
    }

    private struct Samenvatting {
        let gemiddeld: Int?
        let hoogste: Int?

        init(_ waardes: [Int]) {
            hoogste = waardes.max()
            gemiddeld = waardes.isEmpty
                ? nil : Int((Double(waardes.reduce(0, +)) / Double(waardes.count)).rounded())
        }
    }

    // MARK: Berichten

    /// Het nummer in het FIT-profiel.
    private enum Soort: UInt16 {
        case bestand = 0
        case sessie = 18
        case ronde = 19
        case meting = 20
        case gebeurtenis = 21
        case apparaat = 23
        case activiteit = 34

        /// Het nummer binnen dit bestand, van 0 tot en met 15.
        var plek: UInt8 {
            switch self {
            case .bestand: 0
            case .apparaat: 1
            case .gebeurtenis: 2
            case .meting: 3
            case .ronde: 4
            case .sessie: 5
            case .activiteit: 6
            }
        }
    }

    /// De waarde van een veld. Leeg wordt de waarde die bij FIT "ongeldig" betekent.
    private enum Waarde {
        case keuze(UInt8)
        case getal8(Int?)
        case getal16(Int?)
        case getal32(Int)
        case tijd(Int)
        case serie(UInt32)
        case tekst(String)

        /// De code van het soort getal.
        var soort: UInt8 {
            switch self {
            case .keuze: 0x00
            case .getal8: 0x02
            case .getal16: 0x84
            case .getal32, .tijd: 0x86
            case .serie: 0x8C
            case .tekst: 0x07
            }
        }

        var bytes: Data {
            var data = Data()
            switch self {
            case .keuze(let keuze): data.append(keuze)
            case .getal8(let getal): data.append(Self.passend(getal))
            case .getal16(let getal): data.voegToe(Self.passend(getal) as UInt16)
            case .getal32(let getal), .tijd(let getal):
                data.voegToe(Self.passend(getal) as UInt32)
            case .serie(let nummer): data.voegToe(nummer)
            case .tekst(let tekst): data.append(Data(tekst.utf8) + [0])
            }
            return data
        }

        /// De hoogste waarde betekent "ongeldig". Een echt getal blijft daaronder.
        private static func passend<Getal: FixedWidthInteger & UnsignedInteger>(_ getal: Int?) -> Getal {
            getal.map { Getal(clamping: min(max(0, $0), Int(Getal.max) - 1)) } ?? .max
        }
    }

    /// De berichten achter elkaar. Elke soort wordt één keer beschreven, vlak
    /// voor het eerste bericht.
    private struct Inhoud {
        private(set) var data = Data()
        private var beschreven: Set<Soort> = []

        /// Eén soort heeft altijd dezelfde velden, in dezelfde volgorde.
        mutating func schrijf(_ soort: Soort, _ velden: [(nummer: UInt8, waarde: Waarde)]) {
            let inhoud = velden.map(\.waarde.bytes)
            if beschreven.insert(soort).inserted {
                data.append(contentsOf: [0x40 | soort.plek, 0, 0])  // laagste byte eerst
                data.voegToe(soort.rawValue)
                data.append(UInt8(velden.count))
                for (veld, bytes) in zip(velden, inhoud) {
                    data.append(contentsOf: [veld.nummer, UInt8(bytes.count), veld.waarde.soort])
                }
            }
            data.append(soort.plek)
            inhoud.forEach { data.append($0) }
        }
    }
}

extension Data {
    /// Laagste byte eerst.
    fileprivate mutating func voegToe(_ getal: some FixedWidthInteger) {
        Swift.withUnsafeBytes(of: getal.littleEndian) { append(contentsOf: $0) }
    }
}
