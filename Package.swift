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
        // Het zwevende venster om het eiland heen.
        .target(name: "EilandVenster", dependencies: ["RitEilandKern", "EilandBeeld"]),
        // De app zelf.
        .executableTarget(
            name: "RitEiland", dependencies: ["RitEilandKern", "EilandBeeld", "EilandVenster"]),
        // Slaat het eiland op als PNG.
        .executableTarget(name: "eiland-png", dependencies: ["RitEilandKern", "EilandBeeld"]),
        .testTarget(
            name: "RitEilandTests",
            dependencies: ["RitEiland", "RitEilandKern", "EilandBeeld", "EilandVenster"]),
        .testTarget(name: "RitEilandKernTests", dependencies: ["RitEilandKern"]),
        .testTarget(name: "EilandBeeldTests", dependencies: ["RitEilandKern", "EilandBeeld"]),
        .testTarget(
            name: "EilandVensterTests",
            dependencies: ["RitEilandKern", "EilandBeeld", "EilandVenster"]),
    ]
)
