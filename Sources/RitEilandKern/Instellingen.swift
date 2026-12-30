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
    /// Leeg: de rit loopt op een nagebootste trainer.
    public var trainer: GevondenTrainer?

    public init(
        ftp: Int = 195, schakelstap: Int = 5,
        hoogsteDoel: Int = Vermogensgrenzen.standaard.hoogste, trainer: GevondenTrainer? = nil
    ) {
        self.ftp = Self.binnen(Self.ftpBereik, ftp)
        self.schakelstap = Self.binnen(Self.schakelstapBereik, schakelstap)
        self.hoogsteDoel = Self.binnen(Self.hoogsteDoelBereik, hoogsteDoel)
        self.trainer = trainer
    }

    /// Een onderdeel dat ontbreekt of niet te lezen is, krijgt de beginwaarde.
    public init(from decoder: any Decoder) throws {
        let bewaard = try decoder.container(keyedBy: CodingKeys.self)
        let begin = Instellingen()
        self.init(
            ftp: (try? bewaard.decode(Int.self, forKey: .ftp)) ?? begin.ftp,
            schakelstap: (try? bewaard.decode(Int.self, forKey: .schakelstap)) ?? begin.schakelstap,
            hoogsteDoel: (try? bewaard.decode(Int.self, forKey: .hoogsteDoel)) ?? begin.hoogsteDoel,
            trainer: try? bewaard.decode(GevondenTrainer.self, forKey: .trainer))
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
