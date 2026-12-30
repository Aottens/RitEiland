import EilandBeeld
import Foundation
import RitEilandKern

// Gebruik: swift run eiland-png [bestand.png]
let argumenten = CommandLine.arguments.dropFirst()
guard argumenten.count <= 1, argumenten.first?.hasPrefix("-") != true else {
    FileHandle.standardError.write(Data("Gebruik: swift run eiland-png [bestand.png]\n".utf8))
    exit(2)
}

let bestand = URL(fileURLWithPath: argumenten.first ?? "uitvoer/eiland.png")
do {
    try EilandAfbeelding.bewaar(EilandAfbeelding.teken(.voorbeeld), als: bestand)
    print(bestand.path)
} catch {
    FileHandle.standardError.write(Data("FOUT: \(bestand.path) niet gemaakt: \(error)\n".utf8))
    exit(1)
}
