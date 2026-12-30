/// Meet of de trainer het doel haalt: 80 en 100 W, elk 3 minuten. Goed is
/// gemiddeld binnen 5 W van het doel, in de laatste 2 minuten van elk blok.
public struct Trainertest: Equatable, Sendable {
    public struct Uitslag: Equatable, Sendable {
        public let doel: Int
        /// Leeg als er te weinig metingen waren.
        public let gemiddeld: Double?

        public var isGoed: Bool {
            gemiddeld.map { abs($0 - Double(doel)) <= Trainertest.speling } ?? false
        }
    }

    public static let speling = 5.0
    public static let meettijd = Duration.seconds(120)
    private static let watts = [80, 100]

    /// Blokken zijn een deel van de FTP, dus de test hangt daar ook van af.
    public static func training(ftp: Int) -> Training {
        Training(
            naam: "Trainertest",
            beschrijving: "80 W en daarna 100 W, elk 3 minuten. Trap rustig door en schakel niet. "
                + "Daarna staat hier of de trainer het doel haalt.",
            blokken: watts.map {
                Blok(duur: .seconds(180), deelVanFTP: Double($0) / Double(ftp))
            })
    }

    private var som = [0, 0]
    private var gemeten = [0, 0]
    private var gemist = [0, 0]
    private var isZuiver = [true, true]

    public init() {}

    /// Verwacht beelden met steeds ongeveer dezelfde tussentijd.
    public mutating func verwerk(_ beeld: Ritbeeld) {
        guard !beeld.isPauze, let blok = beeld.stand.blok, som.indices.contains(blok),
            beeld.stand.resterendInBlok <= Self.meettijd
        else { return }
        // Na schakelen is het een ander doel, en dan zegt de uitslag niets.
        if beeld.stand.doel.watt != Self.watts[blok] { isZuiver[blok] = false }
        if let vermogen = beeld.waardes.gemeten {
            som[blok] += vermogen
            gemeten[blok] += 1
        } else {
            gemist[blok] += 1
        }
    }

    public var uitslagen: [Uitslag] {
        Self.watts.indices.map { blok in
            // Hoogstens 1 op de 10 metingen mag ontbreken.
            let isGenoeg = gemeten[blok] > 0 && gemist[blok] * 9 <= gemeten[blok]
            return Uitslag(
                doel: Self.watts[blok],
                gemiddeld: isGenoeg && isZuiver[blok]
                    ? Double(som[blok]) / Double(gemeten[blok]) : nil)
        }
    }
}
