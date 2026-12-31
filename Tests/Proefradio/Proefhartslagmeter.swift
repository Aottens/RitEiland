import Foundation
import RitEilandKern
import Synchronization

/// Een nagebootste hartslagmeter, byte voor byte. Hoe een echte band of een
/// echt horloge zich gedraagt, bewijst dit niet.
public final class Proefhartslagmeter: Apparaatradio {
    private struct Stand {
        var bereikbaar = true
        var fout: Trainerfout?
        var aangesloten = false
        var wilAansluiten = false
        var pogingen = 0
    }

    public let berichten: AsyncStream<Radiobericht>
    private let meld: AsyncStream<Radiobericht>.Continuation
    private let stand = Mutex(Stand())

    public init() { (berichten, meld) = AsyncStream.makeStream() }

    public var isAangesloten: Bool { stand.withLock { $0.aangesloten } }
    /// Hoe vaak de app probeerde te verbinden.
    public var pogingen: Int { stand.withLock { $0.pogingen } }

    public func sluitAan() {
        stand.withLock { stand in
            stand.pogingen += 1
            if let fout = stand.fout {
                meld.yield(.mislukt(fout))
                return
            }
            stand.wilAansluiten = true
            if stand.bereikbaar { verbind(&stand) }
        }
    }

    public func verbreek() {
        stand.withLock { stand in
            stand.wilAansluiten = false
            raakKwijt(&stand)
        }
    }

    private func verbind(_ stand: inout Stand) {
        stand.aangesloten = true
        meld.yield(.aangesloten(functies: nil))
    }

    private func raakKwijt(_ stand: inout Stand) {
        guard stand.aangesloten else { return }
        stand.aangesloten = false
        meld.yield(.verbroken)
    }

    // MARK: Wat een test kan laten gebeuren

    /// Aansluiten mislukt steeds met deze fout.
    public func geef(_ fout: Trainerfout?) { stand.withLock { $0.fout = fout } }

    public func valWeg() {
        stand.withLock { stand in
            stand.bereikbaar = false
            raakKwijt(&stand)
        }
    }

    public func komTerug() {
        stand.withLock { stand in
            stand.bereikbaar = true
            if stand.wilAansluiten { verbind(&stand) }
        }
    }

    /// Eén bericht zoals een band met contact het stuurt: 8 bits.
    public func meldHartslag(_ hartslag: UInt8, heeftContact: Bool = true) {
        stuur([heeftContact ? 0x06 : 0x04, hartslag])
    }

    public func stuur(_ bytes: [UInt8]) {
        stand.withLock { if $0.aangesloten { meld.yield(.hartslagmeting(Data(bytes))) } }
    }
}
