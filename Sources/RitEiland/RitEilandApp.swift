import AppKit
import RitEilandKern
import SwiftUI

@main
struct RitEilandApp: App {
    @NSApplicationDelegateAdaptor(Appregelaar.self) private var regelaar

    var body: some Scene {
        Window("RitEiland", id: "hoofd") {
            Hoofdvenster(rijder: regelaar.rijder)
        }
    }
}

@MainActor
final class Appregelaar: NSObject, NSApplicationDelegate {
    /// De trainingen zitten in de app. `./install` zet ze erin.
    let rijder = Rijder(
        map: Trainingenmap(
            (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appending(path: "trainingen")))

    /// Een rit loopt door als het hoofdvenster dicht is.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
