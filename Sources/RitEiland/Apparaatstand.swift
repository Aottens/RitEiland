import RitEilandKern
import SwiftUI

/// De naam van een apparaat, met een bolletje en de stand eronder.
private struct Apparaatstand: View {
    let naam: String
    let kleur: Color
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
}

extension Trainertoestand {
    fileprivate var kleur: Color {
        switch self {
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
        Apparaatstand(naam: naam, kleur: toestand.kleur, tekst: tekst)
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
                naam: naam, kleur: apparatuur.hartslagtoestand.kleur,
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

/// Eén korte regel, voor het hoofdvenster. De uitleg staat in Instellingen.
struct Shifterregel: View {
    let naam: String
    let toestand: Shiftertoestand

    var body: some View {
        Label("\(naam): \(Self.tekst(toestand))", systemImage: "plusminus")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }

    static func tekst(_ toestand: Shiftertoestand) -> String {
        switch toestand {
        case .los: "niet verbonden"
        case .verbinden: "verbinden…"
        case .verbonden: "verbonden"
        case .zwijgt: "verbonden, maar hij antwoordt niet"
        case .onleesbaar: "verbonden, maar niet te begrijpen. Zie Instellingen."
        case .ontgrendelen: "wil ontgrendeld worden. Zie Instellingen."
        case .fout(.onbereikbaar): "slaapt of is weg. Druk op een knop."
        case .fout: "niet verbonden. RitEiland blijft het proberen."
        }
    }
}

struct Shifterstand: View {
    let naam: String
    let toestand: Shiftertoestand

    var body: some View {
        Apparaatstand(naam: naam, kleur: kleur, tekst: Self.tekst(toestand))
    }

    private var kleur: Color {
        switch toestand {
        case .los: .gray
        case .verbinden, .zwijgt, .onleesbaar: .orange
        case .verbonden: .green
        case .ontgrendelen, .fout: .red
        }
    }

    static func tekst(_ toestand: Shiftertoestand) -> String {
        switch toestand {
        case .los: "Niet verbonden"
        case .verbinden: "Verbinden…"
        case .verbonden: "Verbonden"
        case .zwijgt:
            "Verbonden, maar hij antwoordt niet. Druk op een knop, of sluit andere apps die hem gebruiken. "
                + "Is het een Zwift Play? Zet hem dan uit en weer aan."
        case .onleesbaar:
            "Verbonden, maar RitEiland begrijpt zijn berichten niet. "
                + "Is het een Zwift Play? Zet hem dan uit en weer aan. "
                + "Is het een Zwift Click? Werk zijn firmware bij met Zwift Companion en sluit die app daarna."
        case .ontgrendelen:
            "Vraagt om ontgrendeling door Zwift. RitEiland kan dat niet en probeert het niet meer. "
                + "Verbind hem één keer met de app van Zwift, sluit die app en klik op Opnieuw."
        case .fout(let fout) where [.bluetoothUit, .geenToestemming].contains(fout): fout.uitleg
        case .fout(.nietGeschikt): "Dit apparaat meldt geen knoppen. RitEiland blijft het proberen."
        case .fout: "Slaapt of is weg. Druk op een knop, dan verbindt RitEiland vanzelf."
        }
    }
}
