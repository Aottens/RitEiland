import AppKit
import RitEilandKern
import Sneltoetsen
import SwiftUI

@main
struct RitEilandApp: App {
    @NSApplicationDelegateAdaptor(Appregelaar.self) private var regelaar

    var body: some Scene {
        Window("RitEiland", id: "hoofd") {
            Hoofdvenster(rijder: regelaar.rijder, ontwerpen: regelaar.ontwerpen)
        }
        Settings {
            Instellingenvenster(rijder: regelaar.rijder)
        }
    }
}

@MainActor
final class Appregelaar: NSObject, NSApplicationDelegate {
    /// De trainingen zitten in de app. `./install` zet ze erin.
    let rijder: Rijder
    /// Zelfgemaakte trainingen. Die blijven staan bij een nieuwe versie van de app.
    let ontwerpen: Ontwerpenlijst
    private let antwoord: @MainActor () -> Void
    private let wachttijd: Duration
    /// De rit gaat verloren als de app sluit. Waar betekent: probeer het nog een keer.
    private let vraagOpnieuw: @MainActor (String) -> Bool
    private var sluitAf = false

    override convenience init() {
        self.init(
            rijder: Rijder(
                map: Trainingenmap(
                    (Bundle.main.resourceURL ?? Bundle.main.bundleURL)
                        .appending(path: "trainingen")),
                apparatuur: Apparatuur(opslag: Instellingenopslag()),
                // Niet in Documenten: daar vraagt macOS eerst toestemming voor,
                // en dan kan een rit blijven hangen op die vraag.
                ritmap: Ritmap(
                    plek: .homeDirectory.appending(path: "Fietsritten"),
                    logplek: .applicationSupportDirectory
                        .appending(path: "RitEiland/Lopende ritten")),
                toetsenbord: Systeemtoetsenbord()),
            ontwerpen: Ontwerpenlijst(
                Ontwerpmap(
                    .applicationSupportDirectory.appending(path: "RitEiland/Trainingen"))),
            antwoord: { NSApp.reply(toApplicationShouldTerminate: true) })
    }

    /// - Parameters:
    ///   - antwoord: laat macOS de app sluiten.
    ///   - wachttijd: langer houdt een trainer die zwijgt het sluiten niet op.
    init(
        rijder: Rijder, ontwerpen: Ontwerpenlijst, wachttijd: Duration = .seconds(10),
        vraagOpnieuw: @escaping @MainActor (String) -> Bool = Appregelaar.vraag,
        antwoord: @escaping @MainActor () -> Void
    ) {
        self.rijder = rijder
        self.ontwerpen = ontwerpen
        self.wachttijd = wachttijd
        self.vraagOpnieuw = vraagOpnieuw
        self.antwoord = antwoord
    }

    func applicationDidFinishLaunching(_ melding: Notification) {
        rijder.herstelRitten()
        rijder.apparatuur.begin()
    }

    private static func vraag(_ fout: String) -> Bool {
        let vraag = NSAlert()
        vraag.alertStyle = .critical
        vraag.messageText = "Je rit is nog niet bewaard"
        vraag.informativeText = fout
        vraag.addButton(withTitle: "Probeer opnieuw")
        vraag.addButton(withTitle: "Sluit en verlies de rit").hasDestructiveAction = true
        return vraag.runModal() == .alertFirstButtonReturn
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
            while rijder.isAlleenInGeheugen, vraagOpnieuw(rijder.bewaarfout ?? "") {
                await rijder.bewaarOpnieuw().value
            }
            antwoord()
        }
        return .terminateLater
    }

    /// Een rit loopt door als het hoofdvenster dicht is.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
