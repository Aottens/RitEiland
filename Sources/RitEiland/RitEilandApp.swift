import AppKit
import SwiftUI

@main
struct RitEilandApp: App {
    @NSApplicationDelegateAdaptor(Appregelaar.self) private var regelaar

    var body: some Scene {
        Window("RitEiland", id: "hoofd") {
            Hoofdvenster(speler: regelaar.speler)
        }
        .windowResizability(.contentSize)
    }
}

@MainActor
final class Appregelaar: NSObject, NSApplicationDelegate {
    let speler = Voorbeeldspeler()

    func applicationDidFinishLaunching(_ notification: Notification) {
        speler.start()
    }

    /// Het eiland blijft staan als het hoofdvenster dicht is.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

private struct Hoofdvenster: View {
    let speler: Voorbeeldspeler

    var body: some View {
        VStack(spacing: 16) {
            Text("Het eiland staat bovenaan je scherm")
                .font(.headline)
                .opacity(speler.isBezig ? 1 : 0)
            Text("Alle waardes zijn verzonnen. Er is nog geen trainer verbonden.")
                .foregroundStyle(.secondary)
            Button(speler.isBezig ? "Verberg eiland" : "Toon eiland") {
                if speler.isBezig { speler.stop() } else { speler.start() }
            }
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .padding(32)
    }
}
