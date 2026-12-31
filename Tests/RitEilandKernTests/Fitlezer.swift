import Foundation

@testable import RitEilandKern

/// Leest een .fit volgens de openbare beschrijving, los van de schrijver.
/// Kent geen namen: alleen nummers van berichten en velden.
struct Fitlezer {
    struct Bericht: Equatable {
        let soort: Int
        /// Een veld met de waarde "ongeldig" staat er niet in.
        let getallen: [Int: Int]
        let teksten: [Int: String]
    }
    struct Fout: Error { let uitleg: String }

    let berichten: [Bericht]

    init(_ data: Data) throws {
        let bytes = [UInt8](data)
        func getal(_ plek: Int, _ lengte: Int) throws -> Int {
            guard plek + lengte <= bytes.count else { throw Fout(uitleg: "te kort") }
            return (0..<lengte).reduce(0) { $0 | Int(bytes[plek + $1]) << (8 * $1) }
        }
        guard bytes.count > 16, bytes[0] == 14, Array(bytes[8..<12]) == Array(".FIT".utf8) else {
            throw Fout(uitleg: "kop")
        }
        let eind = 14 + (try getal(4, 4))
        guard bytes.count == eind + 2 else { throw Fout(uitleg: "lengte") }
        // Over het hele bestand met de som erbij komt deze som altijd op 0 uit.
        guard Fit.controlesom(data) == 0, Fit.controlesom(data.prefix(14)) == 0 else {
            throw Fout(uitleg: "controlesom")
        }
        var vormen: [UInt8: (soort: Int, velden: [(nummer: Int, lengte: Int, type: UInt8)])] = [:]
        var gelezen: [Bericht] = []
        var plek = 14
        while plek < eind {
            let kop = bytes[plek]
            plek += 1
            if kop & 0x40 != 0 {
                guard bytes[plek + 1] == 0 else { throw Fout(uitleg: "bytevolgorde") }
                let aantal = Int(bytes[plek + 4])
                let soort = try getal(plek + 2, 2)
                plek += 5
                vormen[kop & 15] = (soort, (0..<aantal).map {
                    let veld = plek + 3 * $0
                    return (Int(bytes[veld]), Int(bytes[veld + 1]), bytes[veld + 2])
                })
                plek += 3 * aantal
            } else {
                guard let vorm = vormen[kop & 15] else { throw Fout(uitleg: "zonder vorm") }
                var getallen: [Int: Int] = [:]
                var teksten: [Int: String] = [:]
                for veld in vorm.velden {
                    if veld.type == 7 {
                        teksten[veld.nummer] = String(
                            decoding: bytes[plek..<(plek + veld.lengte)].prefix { $0 != 0 }, as: UTF8.self)
                    } else {
                        let waarde = try getal(plek, veld.lengte)
                        if waarde != 1 << (8 * veld.lengte) - 1 { getallen[veld.nummer] = waarde }
                    }
                    plek += veld.lengte
                }
                gelezen.append(Bericht(soort: vorm.soort, getallen: getallen, teksten: teksten))
            }
        }
        guard plek == eind else { throw Fout(uitleg: "past niet") }
        berichten = gelezen
    }

    func alle(_ soort: Int) -> [Bericht] { berichten.filter { $0.soort == soort } }
    var metingen: [Bericht] { alle(20) }
    var sessie: [Int: Int] { alle(18).first?.getallen ?? [:] }
    /// Per start of stop van de klok: het soort en de seconde sinds het begin.
    var klok: [[Int]] {
        alle(21).map { [$0.getallen[1] ?? -1, ($0.getallen[253] ?? 0) - (sessie[2] ?? 0)] }
    }
    /// De seconden sinds het begin waarop er een meting is.
    var seconden: [Int] { metingen.map { ($0.getallen[253] ?? 0) - (sessie[2] ?? 0) } }
}
