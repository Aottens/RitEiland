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
        Settings {
            Instellingenvenster(
                apparatuur: regelaar.rijder.apparatuur, isBezig: regelaar.rijder.isBezig)
        }
    }
}

@MainActor
final class Appregelaar: NSObject, NSApplicationDelegate {
    /// De trainingen zitten in de app. `./install` zet ze erin.
    let rijder: Rijder
    private let antwoord: @MainActor () -> Void
    private let wachttijd: Duration
    private var sluitAf = false

    override convenience init() {
        self.init(
            rijder: Rijder(
                map: Trainingenmap(
                    (Bundle.main.resourceURL ?? Bundle.main.bundleURL)
                        .appending(path: "trainingen")),
                apparatuur: Apparatuur(opslag: Instellingenopslag())),
            antwoord: { NSApp.reply(toApplicationShouldTerminate: true) })
    }

    /// - Parameters:
    ///   - antwoord: laat macOS de app sluiten.
    ///   - wachttijd: langer houdt een trainer die zwijgt het sluiten niet op.
    init(
        rijder: Rijder, wachttijd: Duration = .seconds(10), antwoord: @escaping @MainActor () -> Void
    ) {
        self.rijder = rijder
        self.wachttijd = wachttijd
        self.antwoord = antwoord
    }

    func applicationDidFinishLaunching(_ melding: Notification) {
        rijder.apparatuur.begin()
    }

    /// Command + Q: eerst krijgt de trainer het rustdoel, dan pas sluit de app.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !sluitAf else { return .terminateLater }
        sluitAf = true
        let klaar = Task { await rijder.sluitAf() }
        let limiet = Task { try? await Task.sleep(for: wachttijd) }
        Task {
            await klaar.value
            limiet.cancel()
        }
        Task {
            await limiet.value
            antwoord()
        }
        return .terminateLater
    }

    /// Een rit loopt door als het hoofdvenster dicht is.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
