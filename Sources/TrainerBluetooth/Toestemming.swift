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

/// Naar wat voor apparaat de app zoekt, en wat het moet kunnen.
public enum Apparaatsoort: Sendable {
    case trainer
    case hartslagmeter

    /// Zonder deze dienst is het apparaat niet geschikt.
    var hoofddienst: CBUUID {
        switch self {
        case .trainer: Dienst.fiets
        case .hartslagmeter: Dienst.hartslag
        }
    }

    var diensten: [CBUUID] {
        switch self {
        case .trainer: [Dienst.fiets, Dienst.vermogen]
        case .hartslagmeter: [Dienst.hartslag]
        }
    }

    /// Zonder berichten van dit kenmerk doet het apparaat niets voor de app.
    var hoofdkenmerk: CBUUID {
        switch self {
        case .trainer: Kenmerk.bediening
        case .hartslagmeter: Kenmerk.hartslagmeting
        }
    }

    func kenmerken(van dienst: CBUUID) -> [CBUUID] {
        switch dienst {
        case Dienst.fiets:
            [Kenmerk.functies, Kenmerk.fietsdata, Kenmerk.bediening, Kenmerk.status]
        case Dienst.vermogen: [Kenmerk.vermogensmeting]
        default: [Kenmerk.hartslagmeting]
        }
    }
}

enum Dienst {
    static let fiets = CBUUID(string: Ftms.dienst)
    static let vermogen = CBUUID(string: Ftms.vermogensdienst)
    static let hartslag = CBUUID(string: Hartslagmeting.dienst)
}

enum Kenmerk {
    static let functies = CBUUID(string: Ftms.functies)
    static let fietsdata = CBUUID(string: Ftms.fietsdata)
    static let bediening = CBUUID(string: Ftms.bediening)
    static let status = CBUUID(string: Ftms.status)
    static let vermogensmeting = CBUUID(string: Ftms.vermogensmeting)
    static let hartslagmeting = CBUUID(string: Hartslagmeting.kenmerk)
}
