import Foundation

/// Een gereden rit: wat er elke seconde op schijf is gezet.
///
/// Het logboek is een tekstbestand. De eerste regel is de kop, daarna volgt één
/// regel per seconde. Een half geschreven of beschadigde regel telt niet mee,
/// zodat na een crash alles daarvoor bruikbaar blijft.
public struct Ritverslag: Equatable, Sendable {
    public struct Kop: Codable, Equatable, Sendable {
        /// Hoger dan dit kan de app niet lezen.
        public static let hoogsteVersie = 1

        public var versie = hoogsteVersie
        public let naam: String
        /// Seconden sinds 1 januari 1970 UTC.
        public let begin: Int
        /// Zo veel seconden loopt de plaatselijke tijd voor op UTC.
        public let tijdzone: Int
        /// Gereden op de nagebootste trainer: vermogen en cadans zijn verzonnen.
        public let isNagebootst: Bool

        public init(naam: String, begin: Int, tijdzone: Int, isNagebootst: Bool) {
            self.naam = naam
            self.begin = begin
            self.tijdzone = tijdzone
            self.isNagebootst = isNagebootst
        }
    }

    /// Een nieuwe meetwaarde komt hier als extra, niet verplicht veld bij.
    public struct Regel: Codable, Equatable, Sendable {
        /// Milliseconden op de echte klok sinds het begin van de rit.
        public let ms: Int
        /// Milliseconden dat de rit tot nu toe echt liep.
        public let gereden: Int
        /// Vanaf dit moment loopt de rit. Anders staat hij stil.
        public let loopt: Bool
        /// Leeg betekent: niet gemeten. Dat is iets anders dan 0.
        public let vermogen: Int?
        public let cadans: Int?
        /// Ontbreekt in logboeken van voor de hartslagmeter.
        public let hartslag: Int?

        public init(
            ms: Int, gereden: Int, loopt: Bool, vermogen: Int?, cadans: Int?, hartslag: Int?
        ) {
            self.ms = ms
            self.gereden = gereden
            self.loopt = loopt
            self.vermogen = vermogen
            self.cadans = cadans
            self.hartslag = hartslag
        }
    }

    public enum Leesfout: LocalizedError, Equatable {
        case geenKop
        case geenRegels
        case nieuwereVersie

        public var errorDescription: String? {
            switch self {
            case .geenKop: "Het begin van het bestand is niet te lezen."
            case .geenRegels: "De metingen in het bestand zijn niet te lezen."
            case .nieuwereVersie: "Het bestand is gemaakt met een nieuwere versie van RitEiland."
            }
        }
    }

    public let kop: Kop
    public let regels: [Regel]

    public init(kop: Kop, regels: [Regel]) {
        self.kop = kop
        self.regels = regels
    }

    /// Een rit telt pas als er minstens één seconde is gereden.
    public var isGereden: Bool { (regels.last?.gereden ?? 0) >= 1000 }

    // MARK: Logboek

    public static func lees(_ data: Data) throws(Leesfout) -> Ritverslag {
        let lezer = JSONDecoder()
        var stukken = data.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)[...]
        guard let eerste = stukken.popFirst(),
            let kop = try? lezer.decode(Kop.self, from: eerste)
        else { throw .geenKop }
        guard kop.versie <= Kop.hoogsteVersie else { throw .nieuwereVersie }
        var regels: [Regel] = []
        for stuk in stukken {
            guard let regel = try? lezer.decode(Regel.self, from: stuk) else { continue }
            // Tijd loopt nooit terug.
            guard regel.ms >= regels.last?.ms ?? 0, regel.gereden >= regels.last?.gereden ?? 0
            else { continue }
            regels.append(regel)
        }
        // Eén halve regel is een crash vlak na het begin. Meer betekent schade.
        if regels.isEmpty, stukken.count(where: { !$0.isEmpty }) > 1 { throw .geenRegels }
        return Ritverslag(kop: kop, regels: regels)
    }

    static func logregel(_ waarde: some Encodable) -> Data {
        let schrijver = JSONEncoder()
        schrijver.outputFormatting = .sortedKeys
        // Alleen getallen en tekst: dit kan niet mislukken.
        return (try? schrijver.encode(waarde)).map { $0 + Data("\n".utf8) } ?? Data()
    }

    // MARK: Wat er in de .fit komt

    /// Een aaneengesloten stuk waarin de rit liep.
    struct Stuk: Equatable {
        let begin: Int
        var eind: Int
        var metingen: [Regel] = []
    }

    /// Verdeelt de rit in stukken zonder stilstand.
    ///
    /// Slaapt de Mac, dan zijn er geen regels. De klok van de rit staat dan ook
    /// stil. Loopt de echte klok ineens verder dan die van de rit, dan was dat stilstand.
    var stukken: [Stuk] {
        var klaar: [Stuk] = []
        var open: Stuk?
        var vorige: Regel?
        var laatsteSeconde = -1
        for regel in regels {
            if let vorige, var stuk = open {
                let gereden = regel.gereden - vorige.gereden
                if regel.ms - vorige.ms - gereden >= 1000 {
                    stuk.eind = vorige.ms + gereden
                    klaar.append(stuk)
                    open = nil
                }
            }
            if regel.loopt {
                var stuk = open ?? Stuk(begin: regel.ms, eind: regel.ms)
                stuk.eind = regel.ms
                // Eén meting per seconde: fijner kan een .fit niet.
                if regel.ms / 1000 > laatsteSeconde {
                    laatsteSeconde = regel.ms / 1000
                    stuk.metingen.append(regel)
                }
                open = stuk
            } else if var stuk = open {
                stuk.eind = regel.ms
                klaar.append(stuk)
                open = nil
            }
            vorige = regel
        }
        if let open { klaar.append(open) }
        return klaar
    }
}
