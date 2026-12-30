@preconcurrency import CoreBluetooth
import Foundation
import RitEilandKern

/// Zoekt trainers in de buurt. Opent Bluetooth pas bij `zoek`.
public struct BluetoothZoeker: Trainerzoeker {
    public init() {}

    public func zoek() -> AsyncStream<Zoekbericht> {
        AsyncStream { uitvoer in
            guard magBluetoothOpenen else {
                uitvoer.yield(.mislukt(.geenToestemming))
                uitvoer.finish()
                return
            }
            let zoektocht = Zoektocht(uitvoer)
            uitvoer.onTermination = { _ in zoektocht.stop() }
            zoektocht.begin()
        }
    }
}

/// Alles hierin gebeurt op `rij`.
private final class Zoektocht: NSObject, CBCentralManagerDelegate, @unchecked Sendable {
    private let uitvoer: AsyncStream<Zoekbericht>.Continuation
    private let rij = DispatchQueue(label: "RitEiland.zoeker")
    private var centrale: CBCentralManager?
    private var gemeld: [UUID: String] = [:]

    init(_ uitvoer: AsyncStream<Zoekbericht>.Continuation) { self.uitvoer = uitvoer }

    func begin() {
        rij.async { self.centrale = CBCentralManager(delegate: self, queue: self.rij) }
    }

    func stop() {
        rij.async {
            if self.centrale?.state == .poweredOn { self.centrale?.stopScan() }
            self.centrale?.delegate = nil
            self.centrale = nil
        }
    }

    func centralManagerDidUpdateState(_ centrale: CBCentralManager) {
        if let fout = fout(bij: centrale.state) { uitvoer.yield(.mislukt(fout)) }
        guard centrale.state == .poweredOn else { return }
        // Een trainer die al met deze Mac verbonden is, zendt zijn naam soms niet meer uit.
        for apparaat in centrale.retrieveConnectedPeripherals(withServices: [Dienst.fiets]) {
            meld(apparaat, naam: apparaat.name)
        }
        // Zonder filter: FTMS mag ook alleen in de service data staan (FTMS 3.1), en
        // het filter van macOS kijkt daar niet naar.
        centrale.scanForPeripherals(withServices: nil)
    }

    func centralManager(
        _ centrale: CBCentralManager, didDiscover apparaat: CBPeripheral,
        advertisementData gegevens: [String: Any], rssi: NSNumber
    ) {
        let diensten = gegevens[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let data = gegevens[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data] ?? [:]
        // Ook alleen Cycling Power: zo ziet de eigenaar een trainer met oude
        // firmware, en krijgt daarna te horen wat eraan schort.
        guard diensten.contains(Dienst.fiets) || data[Dienst.fiets] != nil
            || diensten.contains(Dienst.vermogen)
        else { return }
        meld(
            apparaat,
            naam: gegevens[CBAdvertisementDataLocalNameKey] as? String ?? apparaat.name)
    }

    private func meld(_ apparaat: CBPeripheral, naam: String?) {
        // De naam komt soms pas in een later bericht.
        let naam = naam ?? gemeld[apparaat.identifier] ?? "Naamloos apparaat"
        guard gemeld[apparaat.identifier] != naam else { return }
        gemeld[apparaat.identifier] = naam
        uitvoer.yield(.gevonden(GevondenTrainer(id: apparaat.identifier, naam: naam)))
    }
}
