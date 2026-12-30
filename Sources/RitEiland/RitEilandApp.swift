import EilandBeeld
import RitEilandKern
import SwiftUI

/// Voorlopig alleen een gewoon venster met verzonnen waardes.
/// Het zwevende eiland rond de camera is stap 1 van het plan.
@main
struct RitEilandApp: App {
    var body: some Scene {
        Window("RitEiland", id: "hoofd") {
            VStack(spacing: 24) {
                EilandView(waardes: .voorbeeld, uitsparing: .nep)
                Text("Dit is de basis. De waardes zijn verzonnen.")
                    .foregroundStyle(.secondary)
            }
            .padding(32)
        }
        .windowResizability(.contentSize)
    }
}
