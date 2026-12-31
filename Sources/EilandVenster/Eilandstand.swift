import EilandBeeld
import Observation
import RitEilandKern

/// Wat het eiland nu laat zien. De app vult dit, het venster tekent het.
@MainActor
@Observable
public final class Eilandstand {
    public var waardes: EilandWaardes
    /// Waarom de rit stilstaat. Leeg als hij loopt.
    public var pauze: Pauzereden?
    /// Opengeklapt, met de knoppen zichtbaar.
    public internal(set) var isOpen = false
    public internal(set) var uitsparing = Uitsparing.nep

    public init(waardes: EilandWaardes) {
        self.waardes = waardes
    }
}
