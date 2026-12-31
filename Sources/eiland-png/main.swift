import EilandBeeld
import Foundation
import RitEilandKern

let gebruik = """
    Gebruik: swift run eiland-png [--straks] [--pauze | --niet-getrapt | --trainer-weg] [--open] [bestand.png]

    """

func stop(_ tekst: String, code: Int32) -> Never {
    FileHandle.standardError.write(Data(tekst.utf8))
    exit(code)
}

var waardes = EilandWaardes.voorbeeld
var isOpen = false
var pauze: Pauzereden?
var bestanden: [String] = []
for argument in CommandLine.arguments.dropFirst() {
    switch argument {
    case "--straks":
        waardes.resterend = .seconds(8)
        waardes.volgendDoel = 145
    case "--pauze":
        pauze = .zelf
        waardes.doel = 50
        waardes.gemeten = 50
    case "--niet-getrapt":
        pauze = .nietGetrapt
        waardes.doel = 50
        waardes.gemeten = 0
        waardes.cadans = 0
    case "--trainer-weg":
        pauze = .trainerWeg
        waardes.doel = 50
        waardes.gemeten = nil
        waardes.cadans = nil
    case "--open": isOpen = true
    case _ where argument.hasPrefix("-"): stop(gebruik, code: 2)
    default: bestanden.append(argument)
    }
}
guard bestanden.count <= 1 else { stop(gebruik, code: 2) }

let bestand = URL(fileURLWithPath: bestanden.first ?? "uitvoer/eiland.png")
do {
    let beeld = try EilandAfbeelding.teken(waardes, isOpen: isOpen, pauze: pauze)
    try EilandAfbeelding.bewaar(beeld, als: bestand)
    print(bestand.path)
} catch {
    stop("FOUT: \(bestand.path) niet gemaakt: \(error)\n", code: 1)
}
