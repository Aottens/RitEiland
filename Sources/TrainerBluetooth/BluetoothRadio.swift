@preconcurrency import CoreBluetooth
import Foundation
import RitEilandKern

/// De verbinding met één trainer, hartslagmeter of shifter via CoreBluetooth. Opent Bluetooth pas bij `sluitAan`.
///
/// Alles gebeurt op `rij`, ook wat CoreBluetooth meldt.
public final class BluetoothRadio: NSObject, Trainerradio, @unchecked Sendable {
    public let berichten: AsyncStream<Radiobericht>
    private let meld: AsyncStream<Radiobericht>.Continuation
    private let id: UUID
    private let soort: Apparaatsoort
    private let rij = DispatchQueue(label: "RitEiland.radio")

    private var centrale: CBCentralManager?
    private var wilAansluiten = false
    private var isAangesloten = false
    /// De vorige verbinding wordt nog verbroken. Pas daarna begint een nieuwe,
    /// anders lijkt die melding over de nieuwe verbinding te gaan.
    private var wachtOpVerbreken = false
    private var apparaat: CBPeripheral?
    /// Pas gevuld als het apparaat hierop berichten stuurt.
    private var hoofdkenmerk: CBCharacteristic?
    private var schrijfkenmerk: CBCharacteristic?
    private var functies: Data?
    /// Wat nog moet gebeuren voordat het apparaat klaar is.
    private var teDoen: Set<CBUUID> = []

    public init(id: UUID, soort: Apparaatsoort = .trainer) {
        self.id = id
        self.soort = soort
        (berichten, meld) = AsyncStream.makeStream()
    }

    deinit { meld.finish() }

    // MARK: Wat de kern vraagt

    public func sluitAan() {
        rij.async { [self] in
            guard magBluetoothOpenen else {
                meld.yield(.mislukt(.geenToestemming))
                return
            }
            if isAangesloten {
                meld.yield(.aangesloten(functies: functies))
                return
            }
            guard !wilAansluiten else { return }
            wilAansluiten = true
            if let centrale {
                ga(met: centrale)
            } else {
                // Daarna komt `centralManagerDidUpdateState`.
                centrale = CBCentralManager(delegate: self, queue: rij)
            }
        }
    }

    public func schrijf(_ opdracht: Data) {
        rij.async { [self] in
            guard isAangesloten, let apparaat, let schrijfkenmerk else {
                meld.yield(.nietGeschreven)
                return
            }
            // Een trainer moet elke opdracht bevestigen. Een shifter kan dat niet altijd.
            let zonderBevestiging =
                soort == .shifter && schrijfkenmerk.properties.contains(.writeWithoutResponse)
            apparaat.writeValue(
                opdracht, for: schrijfkenmerk,
                type: zonderBevestiging ? .withoutResponse : .withResponse)
        }
    }

    public func verbreek() {
        rij.async { [self] in
            wilAansluiten = false
            laatLos()
        }
    }

    // MARK: Op de rij

    private func ga(met centrale: CBCentralManager) {
        guard centrale.state == .poweredOn else {
            // Nog onbekend? Dan komt er vanzelf een nieuwe stand.
            if let fout = fout(bij: centrale.state) { geefOp(fout) }
            return
        }
        guard !wachtOpVerbreken else { return }
        if let bekend = centrale.retrievePeripherals(withIdentifiers: [id]).first {
            verbind(bekend, via: centrale)
        } else {
            centrale.scanForPeripherals(withServices: nil)
        }
    }

    private func verbind(_ gevonden: CBPeripheral, via centrale: CBCentralManager) {
        apparaat = gevonden
        gevonden.delegate = self
        centrale.connect(gevonden)
    }

    private func geefOp(_ fout: Trainerfout) {
        guard wilAansluiten else { return }
        wilAansluiten = false
        laatLos()
        meld.yield(.mislukt(fout))
    }

    private func laatLos() {
        let was = apparaat
        vergeet()
        // Zonder Bluetooth is er niets meer om te stoppen of te verbreken.
        guard let centrale, centrale.state == .poweredOn else { return }
        centrale.stopScan()
        wachtOpVerbreken = was?.state == .connected
        if let was { centrale.cancelPeripheralConnection(was) }
    }

    /// Daarna tellen late meldingen van dit apparaat niet meer mee.
    private func vergeet() {
        apparaat?.delegate = nil
        apparaat = nil
        hoofdkenmerk = nil
        schrijfkenmerk = nil
        functies = nil
        teDoen = []
        if isAangesloten {
            isAangesloten = false
            meld.yield(.verbroken)
        }
    }

    private func klaar(met kenmerk: CBUUID) {
        guard teDoen.remove(kenmerk) != nil, teDoen.isEmpty, wilAansluiten else { return }
        guard hoofdkenmerk != nil, schrijfkenmerk != nil || soort.schrijfkenmerk == nil else {
            geefOp(.nietGeschikt)
            return
        }
        wilAansluiten = false
        isAangesloten = true
        meld.yield(.aangesloten(functies: functies))
    }
}

extension BluetoothRadio: CBCentralManagerDelegate {
    public func centralManagerDidUpdateState(_ centrale: CBCentralManager) {
        if centrale.state != .poweredOn {
            wachtOpVerbreken = false
            vergeet()
        }
        if wilAansluiten { ga(met: centrale) }
    }

    public func centralManager(
        _ centrale: CBCentralManager, didDiscover gevonden: CBPeripheral,
        advertisementData: [String: Any], rssi: NSNumber
    ) {
        guard wilAansluiten, apparaat == nil, gevonden.identifier == id else { return }
        centrale.stopScan()
        verbind(gevonden, via: centrale)
    }

    public func centralManager(_ centrale: CBCentralManager, didConnect nieuw: CBPeripheral) {
        guard nieuw === apparaat else { return }
        nieuw.discoverServices(soort.diensten)
    }

    public func centralManager(
        _ centrale: CBCentralManager, didFailToConnect mislukt: CBPeripheral, error: (any Error)?
    ) {
        guard mislukt === apparaat else { return }
        geefOp(.onbereikbaar)
    }

    public func centralManager(
        _ centrale: CBCentralManager, didDisconnectPeripheral weg: CBPeripheral,
        error: (any Error)?
    ) {
        if wachtOpVerbreken, weg.identifier == id {
            wachtOpVerbreken = false
            if wilAansluiten { ga(met: centrale) }
            return
        }
        guard weg === apparaat else { return }
        if isAangesloten { vergeet() } else { geefOp(.onbereikbaar) }
    }
}

extension BluetoothRadio: CBPeripheralDelegate {
    public func peripheral(_ apparaat: CBPeripheral, didDiscoverServices error: (any Error)?) {
        guard apparaat === self.apparaat else { return }
        guard error == nil else {
            geefOp(.onbereikbaar)
            return
        }
        var diensten = apparaat.services ?? []
        // Biedt een shifter de oude en de nieuwe dienst aan, dan is één genoeg.
        // Ze hebben dezelfde kenmerken, dus samen lopen die door elkaar.
        if soort == .shifter {
            diensten = soort.hoofddiensten
                .compactMap { dienst in diensten.first { $0.uuid == dienst } }.prefix(1).map(\.self)
        }
        guard diensten.contains(where: { soort.hoofddiensten.contains($0.uuid) }) else {
            geefOp(.nietGeschikt)
            return
        }
        teDoen = Set(diensten.map(\.uuid))
        for dienst in diensten {
            apparaat.discoverCharacteristics(soort.kenmerken(van: dienst.uuid), for: dienst)
        }
    }

    public func peripheral(
        _ apparaat: CBPeripheral, didDiscoverCharacteristicsFor dienst: CBService,
        error: (any Error)?
    ) {
        guard apparaat === self.apparaat else { return }
        // Een storing zegt niets over wat de trainer kan. Cycling Power is een extraatje.
        if error != nil, soort.hoofddiensten.contains(dienst.uuid) {
            geefOp(.onbereikbaar)
            return
        }
        for kenmerk in dienst.characteristics ?? [] {
            if kenmerk.uuid == soort.schrijfkenmerk { schrijfkenmerk = kenmerk }
            // Alleen om op te schrijven: hier komt nooit een bericht op.
            if kenmerk.uuid == Kenmerk.shifteropdracht { continue }
            // Eerst aanmelden voor antwoorden: zonder dat weigert de trainer
            // elke opdracht (FTMS 4.16.3).
            teDoen.insert(kenmerk.uuid)
            if kenmerk.uuid == Kenmerk.functies {
                apparaat.readValue(for: kenmerk)
            } else {
                apparaat.setNotifyValue(true, for: kenmerk)
            }
        }
        klaar(met: dienst.uuid)
    }

    public func peripheral(
        _ apparaat: CBPeripheral, didUpdateNotificationStateFor kenmerk: CBCharacteristic,
        error: (any Error)?
    ) {
        guard apparaat === self.apparaat else { return }
        if kenmerk.uuid == soort.hoofdkenmerk {
            guard kenmerk.isNotifying else {
                // Ook als het apparaat het later zelf stopzet.
                if isAangesloten { laatLos() } else { geefOp(.onbereikbaar) }
                return
            }
            hoofdkenmerk = kenmerk
        }
        klaar(met: kenmerk.uuid)
    }

    public func peripheral(
        _ apparaat: CBPeripheral, didUpdateValueFor kenmerk: CBCharacteristic, error: (any Error)?
    ) {
        guard apparaat === self.apparaat else { return }
        if kenmerk.uuid == Kenmerk.functies {
            functies = error == nil ? kenmerk.value : nil
            klaar(met: kenmerk.uuid)
            return
        }
        guard error == nil, let data = kenmerk.value else { return }
        switch kenmerk.uuid {
        case Kenmerk.bediening, Kenmerk.shifterantwoord: meld.yield(.antwoord(data))
        case Kenmerk.knoppen: meld.yield(.knoppen(data))
        case Kenmerk.fietsdata: meld.yield(.fietsdata(data))
        case Kenmerk.status: meld.yield(.status(data))
        case Kenmerk.vermogensmeting: meld.yield(.vermogensmeting(data))
        case Kenmerk.hartslagmeting: meld.yield(.hartslagmeting(data))
        default: break
        }
    }

    public func peripheral(
        _ apparaat: CBPeripheral, didWriteValueFor kenmerk: CBCharacteristic, error: (any Error)?
    ) {
        guard apparaat === self.apparaat else { return }
        meld.yield(error == nil ? .geschreven : .nietGeschreven)
    }

    /// Het apparaat heeft zijn diensten veranderd. Opnieuw verbinden leest ze opnieuw.
    public func peripheral(_ apparaat: CBPeripheral, didModifyServices weg: [CBService]) {
        guard apparaat === self.apparaat,
            weg.contains(where: { soort.diensten.contains($0.uuid) })
        else { return }
        if isAangesloten { laatLos() } else { geefOp(.onbereikbaar) }
    }
}
