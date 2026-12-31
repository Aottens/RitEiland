import Foundation

/// Een rit die als .fit op schijf staat.
public struct BewaardeRit: Equatable, Sendable {
    public let plek: URL
    public let isNagebootst: Bool
}

/// Waar de ritten staan: de .fit-bestanden, en de logboeken van ritten die nog
/// lopen of door een crash zijn afgebroken.
public struct Ritmap: Sendable {
    public struct Herstel: Sendable {
        public var bewaard: [BewaardeRit] = []
        /// De uitleg van wat niet lukte.
        public var mislukt: [String] = []
    }

    static let logsoort = "ritlog"

    public let plek: URL
    public let logplek: URL
    /// Zorgt dat het echt op de schijf staat, ook als de stroom daarna wegvalt.
    let leg: @Sendable (Int32) -> Bool

    /// - Parameter leg: alleen voor tests, want echt vastleggen kost elke keer tijd.
    public init(
        plek: URL, logplek: URL, leg: @escaping @Sendable (Int32) -> Bool = Self.legVast
    ) {
        self.plek = plek
        self.logplek = logplek
        self.leg = leg
    }

    /// `fsync` laat de gegevens op een Mac nog in het geheugen van de schijf staan.
    public static let legVast: @Sendable (Int32) -> Bool = { bestand in
        fcntl(bestand, F_FULLFSYNC) == 0 || fsync(bestand) == 0
    }

    /// Begint een rit. Het logboek komt er pas bij de eerste gereden seconde.
    ///
    /// - Parameters:
    ///   - tijd: de verstreken tijd van een klok die doorloopt als de Mac slaapt.
    ///   - nu: de datum en tijd, voor het begin van de rit.
    ///   - bijFout: krijgt de uitleg als het logboek niet te schrijven is, en leeg
    ///     zodra het weer lukt.
    public func begin(
        naam: String, isNagebootst: Bool, tijd: @escaping @Sendable () -> Duration,
        nu: @escaping @Sendable () -> Date = { Date() },
        bijFout: @escaping @Sendable (String?) -> Void = { _ in }
    ) -> Ritopname {
        Ritopname(
            map: self, naam: naam, isNagebootst: isNagebootst, tijd: tijd, nu: nu, bijFout: bijFout)
    }

    /// Maakt alsnog een .fit van elke rit die is afgebroken. Een rit die nu
    /// loopt, is op slot en blijft ongemoeid.
    public func herstel() -> Herstel {
        var herstel = Herstel()
        let bestanden: [URL]
        do {
            bestanden = try FileManager.default.contentsOfDirectory(
                at: logplek, includingPropertiesForKeys: nil)
        } catch CocoaError.fileReadNoSuchFile {
            return herstel
        } catch {
            herstel.mislukt.append(error.localizedDescription)
            return herstel
        }
        for log in bestanden.sorted(by: { $0.path < $1.path })
        where log.pathExtension == Self.logsoort {
            let slot = open(log.path, O_RDONLY | O_EXLOCK | O_NONBLOCK)
            guard slot >= 0 else {
                // Op slot: hier wordt nu aan geschreven.
                if errno != EWOULDBLOCK {
                    herstel.mislukt.append("\(log.lastPathComponent): \(Systeemfout().localizedDescription)")
                }
                continue
            }
            defer { close(slot) }
            do {
                let inhoud = try Data(contentsOf: log)
                // Een leeg bestand blijft over als de schijf bij het begin al vol was.
                let verslag = inhoud.isEmpty ? nil : try Ritverslag.lees(inhoud)
                if let verslag, let bewaard = try bewaar(verslag) { herstel.bewaard.append(bewaard) }
                try FileManager.default.removeItem(at: log)
            } catch let fout as Ritverslag.Leesfout where fout != .nieuwereVersie {
                // Hier is niets meer van te maken. Bewaar het, maar probeer het niet elke keer.
                try? FileManager.default.moveItem(at: log, to: log.appendingPathExtension("onleesbaar"))
                herstel.mislukt.append("\(log.lastPathComponent): \(fout.localizedDescription)")
            } catch {
                herstel.mislukt.append("\(log.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return herstel
    }

    /// Schrijft de .fit. Een eerder bestand blijft altijd staan.
    /// - Returns: leeg als er geen seconde is gereden.
    func bewaar(_ verslag: Ritverslag) throws -> BewaardeRit? {
        guard let inhoud = Fit.bestand(verslag) else { return nil }
        try FileManager.default.createDirectory(at: plek, withIntermediateDirectories: true)
        // Eerst helemaal klaar onder een andere naam, zodat er nooit een halve .fit staat.
        let tijdelijk = plek.appending(path: ".\(UUID().uuidString).deel")
        defer { unlink(tijdelijk.path) }
        let bestand = open(tijdelijk.path, O_WRONLY | O_CREAT | O_EXCL, 0o644)
        guard bestand >= 0 else { throw Systeemfout() }
        do {
            defer { close(bestand) }
            try schrijf(inhoud, naar: bestand, vanaf: 0)
            guard leg(bestand) else { throw Systeemfout() }
        }
        let naam = Self.naam(voor: verslag.kop)
        for nummer in 1... {
            let doel = plek.appending(path: nummer == 1 ? "\(naam).fit" : "\(naam) \(nummer).fit")
            let rit = BewaardeRit(plek: doel, isNagebootst: verslag.kop.isNagebootst)
            if renamex_np(tijdelijk.path, doel.path, UInt32(RENAME_EXCL)) == 0 {
                legMapVast(plek)
                return rit
            }
            guard errno == EEXIST else { throw Systeemfout() }
            // De app viel uit nadat de .fit klaar was, maar voordat het logboek weg was.
            if (try? Data(contentsOf: doel)) == inhoud { return rit }
        }
        return nil
    }

    /// Ook de naam van een nieuw bestand moet een stroomstoring overleven.
    func legMapVast(_ map: URL) {
        let bestand = open(map.path, O_RDONLY)
        guard bestand >= 0 else { return }
        _ = leg(bestand)
        close(bestand)
    }

    /// Bijvoorbeeld "2026-12-31 20.15 Rustig 50 min".
    private static func naam(voor kop: Ritverslag.Kop) -> String {
        let datum = DateFormatter()
        datum.locale = Locale(identifier: "en_US_POSIX")
        datum.timeZone = TimeZone(secondsFromGMT: kop.tijdzone) ?? .gmt
        datum.dateFormat = "yyyy-MM-dd HH.mm"
        let letters = kop.naam.unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0) || $0 == " " || $0 == "-"
        }
        // Kort, want een bestandsnaam mag hoogstens 255 bytes zijn.
        let training = String(String.UnicodeScalarView(letters.prefix(40)))
            .trimmingCharacters(in: .whitespaces)
        return (kop.isNagebootst ? "NAGEBOOTST " : "")
            + datum.string(from: Date(timeIntervalSince1970: TimeInterval(kop.begin)))
            + " " + (training.isEmpty ? "Rit" : training)
    }
}

/// De laatste fout van het systeem, met de uitleg van macOS.
struct Systeemfout: LocalizedError {
    private let code = errno
    var errorDescription: String? { String(cString: strerror(code)) }
}

/// Schrijft alles, ook als het systeem maar een deel tegelijk aanneemt.
func schrijf(_ data: Data, naar bestand: Int32, vanaf begin: Int) throws(Systeemfout) {
    var klaar = 0
    while klaar < data.count {
        let aantal = data.withUnsafeBytes {
            pwrite(bestand, $0.baseAddress! + klaar, data.count - klaar, off_t(begin + klaar))
        }
        if aantal < 0, errno == EINTR { continue }
        guard aantal > 0 else { throw Systeemfout() }
        klaar += aantal
    }
}
