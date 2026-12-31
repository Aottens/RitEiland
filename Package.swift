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
        // De verbinding met de trainer. Alleen hier staat CoreBluetooth.
        .target(name: "TrainerBluetooth", dependencies: ["RitEilandKern"]),
        // Systeembrede sneltoetsen. Alleen hier staat Carbon.
        .target(name: "Sneltoetsen"),
        // De app zelf.
        .executableTarget(
            name: "RitEiland",
            dependencies: [
                "RitEilandKern", "EilandBeeld", "EilandVenster", "TrainerBluetooth", "Sneltoetsen",
            ]),
        // Slaat het eiland op als PNG.
        .executableTarget(name: "eiland-png", dependencies: ["RitEilandKern", "EilandBeeld"]),
        // Een nagebootste trainer die FTMS spreekt, voor de tests.
        .target(name: "Proefradio", dependencies: ["RitEilandKern"], path: "Tests/Proefradio"),
        .testTarget(
            name: "RitEilandTests",
            dependencies: [
                "RitEiland", "RitEilandKern", "EilandBeeld", "EilandVenster", "Proefradio",
                "Sneltoetsen",
            ]),
        .testTarget(name: "SneltoetsenTests", dependencies: ["Sneltoetsen"]),
        .testTarget(name: "RitEilandKernTests", dependencies: ["RitEilandKern", "Proefradio"]),
        .testTarget(
            name: "TrainerBluetoothTests", dependencies: ["TrainerBluetooth", "RitEilandKern"]),
        .testTarget(name: "EilandBeeldTests", dependencies: ["RitEilandKern", "EilandBeeld"]),
        .testTarget(
            name: "EilandVensterTests",
            dependencies: ["RitEilandKern", "EilandBeeld", "EilandVenster"]),
    ]
)
