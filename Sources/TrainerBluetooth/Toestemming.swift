@preconcurrency import CoreBluetooth
import Foundation
import RitEilandKern

/// macOS stopt een programma dat Bluetooth opent zonder uitleg in Info.plist.
/// Die staat alleen in de app, dus tests en `swift run` openen nooit Bluetooth.
var magBluetoothOpenen: Bool {
    Bundle.main.object(forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription") != nil
}

/// Leeg als Bluetooth aan staat, of als macOS het nog niet weet.
func fout(bij stand: CBManagerState) -> Trainerfout? {
    switch stand {
    case .unauthorized: .geenToestemming
    case .poweredOff, .unsupported: .bluetoothUit
    default: nil
    }
}

enum Dienst {
    static let fiets = CBUUID(string: Ftms.dienst)
    static let vermogen = CBUUID(string: Ftms.vermogensdienst)
}

enum Kenmerk {
    static let functies = CBUUID(string: Ftms.functies)
    static let fietsdata = CBUUID(string: Ftms.fietsdata)
    static let bediening = CBUUID(string: Ftms.bediening)
    static let status = CBUUID(string: Ftms.status)
    static let vermogensmeting = CBUUID(string: Ftms.vermogensmeting)
}
