// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "RitEiland",
    platforms: [.macOS(.v27)],
    targets: [
        // De kern: alleen Foundation. Geen vensters, geen Bluetooth.
        .target(name: "RitEilandKern"),
        // Het uiterlijk van het eiland, zonder venster eromheen.
        .target(name: "EilandBeeld", dependencies: ["RitEilandKern"]),
        // De app zelf.
        .executableTarget(name: "RitEiland", dependencies: ["RitEilandKern", "EilandBeeld"]),
        .testTarget(name: "RitEilandKernTests", dependencies: ["RitEilandKern"]),
    ]
)
