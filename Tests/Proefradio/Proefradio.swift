import Foundation
import RitEilandKern
import Synchronization

/// Een nagebootste trainer die FTMS spreekt, byte voor byte.
///
/// Houdt zich aan de regels uit de standaard: eerst besturing vragen, één
/// opdracht tegelijk, en een antwoord op elke opdracht. Hoe een echte Kickr
/// Core zich gedraagt, bewijst dit niet.
public final class Proefradio: Trainerradio {
    /// Hoe de trainer op opdrachten reageert.
    public enum Gedrag: Sendable {
        case gewoon
        /// Neemt de opdracht aan, maar antwoordt nooit.
        case zwijgt
        /// Een andere app heeft de besturing.
        case weigert
        /// Kent de opdracht Start niet.
        case zonderStart
        /// Is nog bezig met de vorige opdracht.
        case neemtNietAan
    }

    private struct Stand {
        var gedrag = Gedrag.gewoon
        var bereikbaar = true
        var fout: Trainerfout?
        var aangesloten = false
        var wilAansluiten = false
        var bestuurd = false
        var opdrachten: [[UInt8]] = []
        var doelen: [Int] = []
        var doel = 0
        var vermogen = 0.0
        var bijgewerktTot = Duration.zero
        var keren = 0
        var trapt = true
    }

    public let berichten: AsyncStream<Radiobericht>
    private let meld: AsyncStream<Radiobericht>.Continuation
    private let stand = Mutex(Stand())
    private let functies: Data
    private let afwijking: Double
    private let geeftCadans: Bool

    /// Kan cadans, vermogen meten en een doel volgen.
    public static let kickr = Data([0x02, 0x40, 0, 0, 0x08, 0, 0, 0])
    /// Kan alleen meten.
    public static let alleenMeten = Data([0x02, 0x40, 0, 0, 0, 0, 0, 0])

    /// - Parameters:
    ///   - afwijking: zo veel watt zit het vermogen naast het doel.
    ///   - geeftCadans: zonder cadans staat er in elk bericht 0 omwentelingen.
    public init(
        functies: Data = Proefradio.kickr, afwijking: Double = 0,
        geeftCadans: Bool = true
    ) {
        self.functies = functies
        self.afwijking = afwijking
        self.geeftCadans = geeftCadans
        (berichten, meld) = AsyncStream.makeStream()
    }

    /// Elk doel dat de trainer aannam.
    public var doelen: [Int] { stand.withLock { $0.doelen } }
    public var opdrachten: [[UInt8]] { stand.withLock { $0.opdrachten } }
    public var isAangesloten: Bool { stand.withLock { $0.aangesloten } }
    /// Hoe vaak de app verbond.
    public var keren: Int { stand.withLock { $0.keren } }

    // MARK: Trainerradio

    public func sluitAan() {
        stand.withLock { stand in
            stand.wilAansluiten = true
            if let fout = stand.fout {
                stand.wilAansluiten = false
                meld.yield(.mislukt(fout))
            } else if stand.bereikbaar {
                verbind(&stand)
            }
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
            if stand.gedrag == .neemtNietAan {
                // Een laat antwoord op het vorige doel, en daarna de weigering.
                antwoord(0x05, .gelukt)
                meld.yield(.nietGeschreven)
                return
            }
            meld.yield(.geschreven)
            let bytes = [UInt8](opdracht)
            stand.opdrachten.append(bytes)
            switch stand.gedrag {
            case .zwijgt: return
            case .weigert:
                antwoord(bytes[0], .geenBesturing)
                return
            case .gewoon, .zonderStart, .neemtNietAan: break
            }
            if bytes == [0x00] {
                stand.bestuurd = true
                antwoord(0x00, .gelukt)
            } else if !stand.bestuurd {
                antwoord(bytes[0], .geenBesturing)
            } else if bytes == [0x07], stand.gedrag == .zonderStart {
                antwoord(0x07, .onbekendeOpdracht)
            } else if bytes == [0x07] {
                antwoord(0x07, .gelukt)
            } else if bytes.count == 3, bytes[0] == 0x05 {
                stand.doel = Int(bytes[1]) | Int(bytes[2]) << 8
                stand.doelen.append(stand.doel)
                antwoord(0x05, .gelukt)
            } else {
                antwoord(bytes[0], .onbekendeOpdracht)
            }
        }
    }

    private func antwoord(_ code: UInt8, _ uitkomst: Trainerantwoord.Uitkomst) {
        meld.yield(.antwoord(Data([0x80, code, uitkomst.rawValue])))
    }

    private func verbind(_ stand: inout Stand) {
        if !stand.aangesloten { stand.keren += 1 }
        stand.aangesloten = true
        meld.yield(.aangesloten(functies: functies))
    }

    private func raakKwijt(_ stand: inout Stand) {
        guard stand.aangesloten else { return }
        stand.aangesloten = false
        stand.bestuurd = false
        stand.doel = 0
        meld.yield(.verbroken)
    }

    // MARK: Wat een test kan laten gebeuren

    public func gedraagJe(_ gedrag: Gedrag) { stand.withLock { $0.gedrag = gedrag } }

    /// Aansluiten mislukt steeds met deze fout.
    public func geef(_ fout: Trainerfout?) { stand.withLock { $0.fout = fout } }

    public func stopMetTrappen() { stand.withLock { $0.trapt = false } }
    public func gaTrappen() { stand.withLock { $0.trapt = true } }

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

    /// Een andere app neemt de trainer over.
    public func neemBesturingAf() {
        stand.withLock { stand in
            stand.bestuurd = false
            meld.yield(.status(Data([0xFF])))
        }
    }

    /// Een bericht met snelheid, cadans 88 of 0 en het vermogen op dit moment.
    public func fietsdata(op nu: Duration) -> Data {
        stand.withLock { stand in
            let naar = stand.doel == 0 || !stand.trapt ? 0 : Double(stand.doel) + afwijking
            stand.vermogen += (naar - stand.vermogen) * (1 - exp(-((nu - stand.bijgewerktTot) / .seconds(2))))
            // Zonder trappen is het vermogen meteen weg.
            if !stand.trapt { stand.vermogen = 0 }
            stand.bijgewerktTot = nu
            let watt = Int(stand.vermogen.rounded())
            return Data([0x44, 0x00, 0xB8, 0x0B, stand.trapt && geeftCadans ? 176 : 0, 0, UInt8(watt & 0xFF), UInt8(watt >> 8)])
        }
    }

    public func meldFietsdata(op nu: Duration) { meld.yield(.fietsdata(fietsdata(op: nu))) }
}
