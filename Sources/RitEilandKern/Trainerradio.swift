import Foundation

/// Wat er over de verbinding binnenkomt, in de volgorde waarin het gebeurt.
public enum Radiobericht: Equatable, Sendable {
    /// Klaar om opdrachten te sturen. Met de inhoud van Fitness Machine Feature, als die te lezen was.
    case aangesloten(functies: Data?)
    /// Aansluiten lukte niet.
    case mislukt(Trainerfout)
    /// Een bestaande verbinding is weg.
    case verbroken
    /// De trainer heeft een opdracht ontvangen. Het antwoord komt apart.
    case geschreven
    /// De trainer nam een opdracht niet aan. Er komt dan geen antwoord.
    case nietGeschreven
    case antwoord(Data)
    case status(Data)
    case fietsdata(Data)
    case vermogensmeting(Data)
}

/// De verbinding met één trainer. Kent alleen bytes en neemt zelf geen besluiten.
public protocol Trainerradio: Sendable {
    /// Alles wat er gebeurt, voor één luisteraar.
    var berichten: AsyncStream<Radiobericht> { get }
    /// Begint met aansluiten. De uitkomst komt als bericht. Is de trainer al
    /// aangesloten, dan komt dat bericht nog een keer.
    func sluitAan()
    func schrijf(_ opdracht: Data)
    /// Stopt ook met aansluiten als dat nog bezig is.
    func verbreek()
}

public struct GevondenTrainer: Codable, Equatable, Identifiable, Sendable {
    /// Geeft macOS aan dit apparaat. Op een andere Mac is het een ander nummer.
    public let id: UUID
    public let naam: String

    public init(id: UUID, naam: String) {
        self.id = id
        self.naam = naam
    }
}

public enum Zoekbericht: Equatable, Sendable {
    case gevonden(GevondenTrainer)
    case mislukt(Trainerfout)
}

public protocol Trainerzoeker: Sendable {
    /// Zoekt tot de luisteraar stopt.
    func zoek() -> AsyncStream<Zoekbericht>
}
