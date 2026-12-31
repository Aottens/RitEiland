import RitEilandKern
import SwiftUI

/// De naam van een apparaat, met een bolletje en de stand eronder.
private struct Apparaatstand: View {
    let naam: String
    let toestand: Trainertoestand
    let tekst: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(naam)
                Text(tekst).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "circle.fill").foregroundStyle(kleur)
        }
        .accessibilityElement(children: .combine)
    }

    private var kleur: Color {
        switch toestand {
        case .los: .gray
        case .verbinden: .orange
        case .verbonden: .green
        case .fout: .red
        }
    }
}

struct Trainerstand: View {
    let naam: String
    let toestand: Trainertoestand

    var body: some View {
        Apparaatstand(naam: naam, toestand: toestand, tekst: tekst)
    }

    private var tekst: String {
        switch toestand {
        case .los: "Niet verbonden"
        case .verbinden: "Verbinden…"
        case .verbonden: "Verbonden"
        case .fout(.onbereikbaar): "Niet gevonden. Trap even. RitEiland blijft zoeken."
        case .fout(let fout): fout.uitleg
        }
    }
}

/// Eén korte regel, voor het hoofdvenster. De uitleg staat in Instellingen.
struct Hartslagregel: View {
    let naam: String
    let apparatuur: Apparatuur

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            Label("\(naam): \(tekst)", systemImage: "heart")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var tekst: String {
        switch apparatuur.hartslagtoestand {
        case .los: "niet verbonden"
        case .verbinden: "verbinden…"
        case .verbonden:
            apparatuur.hartslagmeter?.hartslag.map { "\($0) slagen per minuut" } ?? "geen hartslag"
        case .fout: "niet verbonden. RitEiland blijft het proberen."
        }
    }
}

/// Met de hartslag van dit moment erbij, om te zien of de meter echt meet.
struct Hartslagstand: View {
    let naam: String
    let apparatuur: Apparatuur

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            Apparaatstand(
                naam: naam, toestand: apparatuur.hartslagtoestand,
                tekst: Self.tekst(
                    apparatuur.hartslagtoestand, hartslag: apparatuur.hartslagmeter?.hartslag))
        }
    }

    static func tekst(_ toestand: Trainertoestand, hartslag: Int?) -> String {
        switch toestand {
        case .los: "Niet verbonden"
        case .verbinden: "Verbinden…"
        case .verbonden:
            hartslag.map { "Verbonden: \($0) slagen per minuut" }
                ?? "Verbonden, maar er komt geen hartslag. Zit hij goed?"
        case .fout(let fout) where [.bluetoothUit, .geenToestemming].contains(fout): fout.uitleg
        case .fout(.nietGeschikt): "Geeft nu geen hartslag door. RitEiland blijft het proberen."
        case .fout: "Niet gevonden. Doe hem om of zet hem aan. RitEiland blijft zoeken."
        }
    }
}
