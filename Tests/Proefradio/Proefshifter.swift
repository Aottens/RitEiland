import Foundation
import RitEilandKern
import Synchronization

/// Een nagebootste Zwift Click of Zwift Play, byte voor byte volgens de beschrijvingen in
/// `docs/SHIFTERS.md`. Hoe een echte zich gedraagt, bewijst dit niet.
public final class Proefshifter: Trainerradio {
    public enum Gedrag: Sendable {
        case gewoon
        /// Verbindt, maar zegt nooit iets terug.
        case zwijgt
        /// Vraagt iets dat alleen Zwift kan beantwoorden.
        case wilOntgrendeling
    }

    public enum Soort: Sendable {
        case click
        /// Eén controller met firmware 1.
        case playRechts, playLinks
        /// Links en rechts samen, vanaf firmware 2.
        case playSamen
    }

    private struct Stand {
        var gedrag = Gedrag.gewoon
        var bereikbaar = true
        var fout: Trainerfout?
        var aangesloten = false
        var wilAansluiten = false
        /// Zonder groet stuurt hij niets.
        var isGegroet = false
        var pogingen = 0
        var geschreven: [Data] = []
        var plus = false
        var min = false
    }

    public let berichten: AsyncStream<Radiobericht>
    private let meld: AsyncStream<Radiobericht>.Continuation
    private let stand = Mutex(Stand())
    private let soort: Soort

    public init(_ soort: Soort = .click) {
        self.soort = soort
        (berichten, meld) = AsyncStream.makeStream()
    }

    public var isAangesloten: Bool { stand.withLock { $0.aangesloten } }
    /// Verbonden, en klaar om knoppen te melden.
    public var isGegroet: Bool { stand.withLock { $0.isGegroet } }
    /// Hoe vaak de app probeerde te verbinden.
    public var pogingen: Int { stand.withLock { $0.pogingen } }
    /// Alles wat de app schreef.
    public var geschreven: [Data] { stand.withLock { $0.geschreven } }

    // MARK: Trainerradio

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

    public func schrijf(_ opdracht: Data) {
        stand.withLock { stand in
            guard stand.aangesloten else {
                meld.yield(.nietGeschreven)
                return
            }
            meld.yield(.geschreven)
            stand.geschreven.append(opdracht)
            guard opdracht == Data([0x52, 0x69, 0x64, 0x65, 0x4F, 0x6E]) else { return }
            switch stand.gedrag {
            case .gewoon:
                stand.isGegroet = true
                meld.yield(.antwoord(opdracht + [0x01, 0x03]))
            case .zwijgt: break
            case .wilOntgrendeling: meld.yield(.antwoord(Data([0xFF, 0x03, 0x00, 0x0A])))
            }
        }
    }

    private func verbind(_ stand: inout Stand) {
        stand.aangesloten = true
        meld.yield(.aangesloten(functies: nil))
    }

    private func raakKwijt(_ stand: inout Stand) {
        stand.isGegroet = false
        guard stand.aangesloten else { return }
        stand.aangesloten = false
        meld.yield(.verbroken)
    }

    // MARK: Wat een test kan laten gebeuren

    public func gedraagJe(_ gedrag: Gedrag) { stand.withLock { $0.gedrag = gedrag } }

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

    /// Drukt in of laat los, en meldt dat. Plus is bij een Play de schakelknop
    /// rechts, min die links.
    public func zet(plus: Bool? = nil, min: Bool? = nil) {
        stand.withLock { stand in
            stand.plus = plus ?? stand.plus
            stand.min = min ?? stand.min
            meldKnoppen(stand)
        }
    }

    /// Vasthouden: hetzelfde bericht nog een keer.
    public func herhaal() { stand.withLock { meldKnoppen($0) } }

    /// Eén korte druk op plus of min.
    public func druk(_ stap: Schakelstap) {
        if stap == .zwaarder {
            zet(plus: true)
            zet(plus: false)
        } else {
            zet(min: true)
            zet(min: false)
        }
    }

    public func stuur(_ bytes: [UInt8]) {
        stand.withLock { if $0.isGegroet { meld.yield(.knoppen(Data(bytes))) } }
    }

    private func meldKnoppen(_ stand: Stand) {
        guard stand.isGegroet else { return }
        let plus: UInt8 = stand.plus ? 0 : 1
        let min: UInt8 = stand.min ? 0 : 1
        let bytes: [UInt8] =
            switch soort {
            case .click: [0x37, 0x08, plus, 0x10, min]
            case .playRechts: Self.play(kant: 0, schakelknop: plus)
            case .playLinks: Self.play(kant: 1, schakelknop: min)
            case .playSamen:
                // Los is FF FF FF FF 0F. Bit 8 zit in de 2e byte op plek 1, bit 12 op plek 5.
                [
                    0x23, 0x08, 0xFF, 0xFF & ~(stand.min ? 0x02 : 0) & ~(stand.plus ? 0x20 : 0),
                    0xFF, 0xFF, 0x0F, 0x1A, 0x04, 0x08, 0x00, 0x10, 0x00, 0x1A, 0x04, 0x08, 0x01, 0x10, 0x00,
                ]
            }
        meld.yield(.knoppen(Data(bytes)))
    }

    private static func play(kant: UInt8, schakelknop: UInt8) -> [UInt8] {
        [
            0x07, 0x08, kant, 0x10, 1, 0x18, 1, 0x20, 1, 0x28, 1, 0x30, 1, 0x38, schakelknop, 0x40, 0,
            0x48, 0,
        ]
    }
}
