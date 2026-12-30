import Foundation

/// Eén meting van de trainer. Leeg betekent: niet bekend.
public struct Meting: Equatable, Sendable {
    public let vermogen: Int?
    public let cadans: Int?

    public init(vermogen: Int?, cadans: Int?) {
        self.vermogen = vermogen
        self.cadans = cadans
    }
}

public enum Trainerfout: Error, Equatable, Sendable {
    case nietVerbonden
    case onbereikbaar
    case bluetoothUit
    case geenToestemming
    /// Het apparaat kent geen erg-modus via FTMS.
    case nietGeschikt
    /// De trainer antwoordde niet op tijd op een opdracht.
    case geenAntwoord
    /// De trainer weigerde een opdracht, bijvoorbeeld omdat een andere app stuurt.
    case geweigerd

    /// Voor in een venster.
    public var uitleg: String {
        switch self {
        case .nietVerbonden: "De trainer is niet verbonden."
        case .onbereikbaar: "De trainer is niet te vinden."
        case .bluetoothUit: "Bluetooth staat uit. Zet het aan in Systeeminstellingen."
        case .geenToestemming:
            "RitEiland mag Bluetooth niet gebruiken. "
                + "Zet het aan in Systeeminstellingen > Privacy en beveiliging > Bluetooth."
        case .nietGeschikt:
            "Dit apparaat kan niet in erg-modus via FTMS. "
                + "Is het een Kickr Core? Werk dan de firmware bij met de Wahoo-app."
        case .geenAntwoord: "De trainer antwoordt niet."
        case .geweigerd:
            "De trainer neemt het doel niet aan. Stuurt een andere app de trainer aan? Sluit die dan."
        }
    }
}

/// Wat de app van een trainer nodig heeft. De kern weet niet of er Bluetooth
/// achter zit of een nagebootste trainer.
public protocol Trainer: Actor {
    var isVerbonden: Bool { get async }
    /// Verandert zodra de trainer het laatste doel kwijt kan zijn, dus bij elke
    /// nieuwe verbinding. Zo merkt een rit ook een onderbreking tussen twee metingen.
    var sessie: Int { get async }
    func verbind() async throws(Trainerfout)
    func stelDoelIn(_ doel: Doelvermogen) async throws(Trainerfout)
    func meet() async throws(Trainerfout) -> Meting
}
