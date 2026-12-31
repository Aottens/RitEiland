import Carbon.HIToolbox

/// Een toets met Control, Option en dergelijke erbij.
public struct Sneltoets: Hashable, Sendable {
    let toetscode: UInt32
    let hulptoetsen: UInt32
    /// Zoals het in de vensters staat.
    public let naam: String

    init(toetscode: Int, hulptoetsen: Int, naam: String) {
        self.toetscode = UInt32(toetscode)
        self.hulptoetsen = UInt32(hulptoetsen)
        self.naam = naam
    }

    public static let zwaarder = Sneltoets(
        toetscode: kVK_UpArrow, hulptoetsen: controlKey | optionKey,
        naam: "Control + Option + pijl omhoog")
    public static let lichter = Sneltoets(
        toetscode: kVK_DownArrow, hulptoetsen: controlKey | optionKey,
        naam: "Control + Option + pijl omlaag")
}

/// Toetsen die ook werken als een andere app de focus heeft.
@MainActor
public protocol Toetsenbord: AnyObject {
    /// Legt de toetsen vast. Wat er al vastlag, komt eerst vrij.
    ///
    /// - Returns: de toetsen die niet lukten, omdat ze al bezet zijn.
    func legVast(_ acties: [Sneltoets: @MainActor () -> Void]) -> Set<Sneltoets>
    /// Daarna doen de toetsen weer wat ze in andere apps deden.
    func geefVrij()
}
