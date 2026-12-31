import Foundation

/// Wat de eigenaar zelf kan instellen. Een waarde buiten het bereik wordt
/// teruggebracht naar de dichtstbijzijnde waarde die wel mag.
public struct Instellingen: Codable, Equatable, Sendable {
    public static let ftpBereik = 50...500
    public static let schakelstapBereik = 1...50
    /// Lager dan 100 W maakt de eigen trainingen onmogelijk.
    public static let hoogsteDoelBereik = 100...Vermogensgrenzen.uiterste.upperBound

    public var ftp: Int { didSet { ftp = Self.binnen(Self.ftpBereik, ftp) } }
    public var schakelstap: Int {
        didSet { schakelstap = Self.binnen(Self.schakelstapBereik, schakelstap) }
    }
    public var hoogsteDoel: Int {
        didSet { hoogsteDoel = Self.binnen(Self.hoogsteDoelBereik, hoogsteDoel) }
    }
    /// In seconden. Korter zou de rit bij een hapering al stilzetten.
    public static let pauzeNaBereik = 2...30
    public static let rustwattBereik = Vermogensgrenzen.uiterste.lowerBound...100
    /// In seconden. Bij 0 springt het doel meteen terug.
    public static let terugInBereik = 0...60

    /// Zo veel seconden niet trappen zet de rit stil.
    public var pauzeNa: Int { didSet { pauzeNa = Self.binnen(Self.pauzeNaBereik, pauzeNa) } }
    /// Het doel in een pauze en na de rit.
    public var rustwatt: Int { didSet { rustwatt = Self.binnen(Self.rustwattBereik, rustwatt) } }
    /// In zo veel seconden gaat het doel na een pauze terug naar het blok.
    public var terugIn: Int { didSet { terugIn = Self.binnen(Self.terugInBereik, terugIn) } }
    /// Leeg: de rit loopt op een nagebootste trainer.
    public var trainer: GevondenApparaat?
    /// Leeg: de rit heeft geen hartslag.
    public var hartslagmeter: GevondenApparaat?
    /// Knoppen op het stuur. Leeg: schakelen gaat met de sneltoetsen en het eiland.
    public var shifters: [GevondenApparaat]

    public init(
        ftp: Int = 195, schakelstap: Int = 5,
        hoogsteDoel: Int = Vermogensgrenzen.standaard.hoogste,
        pauzeNa: Int = 3, rustwatt: Int = 50, terugIn: Int = 10, trainer: GevondenApparaat? = nil,
        hartslagmeter: GevondenApparaat? = nil, shifters: [GevondenApparaat] = []
    ) {
        self.ftp = Self.binnen(Self.ftpBereik, ftp)
        self.schakelstap = Self.binnen(Self.schakelstapBereik, schakelstap)
        self.hoogsteDoel = Self.binnen(Self.hoogsteDoelBereik, hoogsteDoel)
        self.pauzeNa = Self.binnen(Self.pauzeNaBereik, pauzeNa)
        self.rustwatt = Self.binnen(Self.rustwattBereik, rustwatt)
        self.terugIn = Self.binnen(Self.terugInBereik, terugIn)
        self.trainer = trainer
        self.hartslagmeter = hartslagmeter
        self.shifters = shifters
    }

    /// Een onderdeel dat ontbreekt of niet te lezen is, krijgt de beginwaarde.
    public init(from decoder: any Decoder) throws {
        let bewaard = try decoder.container(keyedBy: CodingKeys.self)
        let begin = Instellingen()
        self.init(
            ftp: (try? bewaard.decode(Int.self, forKey: .ftp)) ?? begin.ftp,
            schakelstap: (try? bewaard.decode(Int.self, forKey: .schakelstap)) ?? begin.schakelstap,
            hoogsteDoel: (try? bewaard.decode(Int.self, forKey: .hoogsteDoel)) ?? begin.hoogsteDoel,
            pauzeNa: (try? bewaard.decode(Int.self, forKey: .pauzeNa)) ?? begin.pauzeNa,
            rustwatt: (try? bewaard.decode(Int.self, forKey: .rustwatt)) ?? begin.rustwatt,
            terugIn: (try? bewaard.decode(Int.self, forKey: .terugIn)) ?? begin.terugIn,
            trainer: try? bewaard.decode(GevondenApparaat.self, forKey: .trainer),
            hartslagmeter: try? bewaard.decode(GevondenApparaat.self, forKey: .hartslagmeter),
            shifters: (try? bewaard.decode([GevondenApparaat].self, forKey: .shifters)) ?? [])
    }

    public var grenzen: Vermogensgrenzen {
        Vermogensgrenzen(laagste: Vermogensgrenzen.standaard.laagste, hoogste: hoogsteDoel)
    }

    private static func binnen(_ bereik: ClosedRange<Int>, _ waarde: Int) -> Int {
        min(max(waarde, bereik.lowerBound), bereik.upperBound)
    }
}

/// Bewaart de instellingen op deze Mac.
public struct Instellingenopslag {
    private static let sleutel = "instellingen"
    private let plek: UserDefaults

    public init(_ plek: UserDefaults = .standard) { self.plek = plek }

    public func lees() -> Instellingen {
        guard let data = plek.data(forKey: Self.sleutel),
            let bewaard = try? JSONDecoder().decode(Instellingen.self, from: data)
        else { return Instellingen() }
        return bewaard
    }

    public func bewaar(_ instellingen: Instellingen) {
        // Gewone getallen en tekst: dit kan niet mislukken.
        plek.set(try? JSONEncoder().encode(instellingen), forKey: Self.sleutel)
    }
}
