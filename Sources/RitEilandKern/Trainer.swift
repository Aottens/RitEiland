/// Eén meting van de trainer.
public struct Meting: Equatable, Sendable {
    public let vermogen: Int
    public let cadans: Int

    public init(vermogen: Int, cadans: Int) {
        self.vermogen = vermogen
        self.cadans = cadans
    }
}

public enum Trainerfout: Error, Equatable {
    case nietVerbonden
    case onbereikbaar
}

/// Wat de app van een trainer nodig heeft. De kern weet niet of er Bluetooth
/// achter zit of een nagebootste trainer.
public protocol Trainer: Actor {
    var isVerbonden: Bool { get async }
    func verbind() async throws(Trainerfout)
    func stelDoelIn(_ doel: Doelvermogen) async throws(Trainerfout)
    func meet() async throws(Trainerfout) -> Meting
}
