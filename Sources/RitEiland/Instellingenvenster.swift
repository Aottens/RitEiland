import RitEilandKern
import Sneltoetsen
import SwiftUI

/// Trainer, FTP, stapgrootte en maximum. Elke wijziging is meteen bewaard.
struct Instellingenvenster: View {
    let rijder: Rijder
    @Bindable private var apparatuur: Apparatuur

    init(rijder: Rijder) {
        self.rijder = rijder
        apparatuur = rijder.apparatuur
    }

    var body: some View {
        Form {
            if rijder.isBezig {
                Label(
                    "Er loopt een rit. Stop die om iets te wijzigen.", systemImage: "lock.fill")
            }
            Group {
                trainer
                rijden
                pauze
            }
            .disabled(rijder.isBezig)
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 640)
        .onDisappear { apparatuur.stopMetZoeken() }
    }

    // MARK: Trainer

    private var trainer: some View {
        Section {
            if let gekozen = apparatuur.instellingen.trainer {
                HStack {
                    Trainerstand(naam: gekozen.naam, toestand: apparatuur.toestand)
                    Spacer()
                    if apparatuur.toestand == .fout(.nietGeschikt) {
                        Button("Opnieuw") { apparatuur.kies(gekozen) }
                    }
                    Button("Vergeet") { apparatuur.vergeetTrainer() }
                }
            } else {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Geen trainer gekozen")
                        Text("Een rit loopt nu op een nagebootste trainer, met verzonnen waardes.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "circle.dashed").foregroundStyle(.secondary)
                }
            }
            ForEach(apparatuur.gevonden.filter { $0.id != apparatuur.instellingen.trainer?.id }) {
                gevonden in
                LabeledContent(gevonden.naam) {
                    Button("Kies") { apparatuur.kies(gevonden) }
                }
            }
            HStack {
                if let fout = apparatuur.zoekfout {
                    Text(fout.uitleg).foregroundStyle(.red)
                } else if apparatuur.zoekt {
                    ProgressView().controlSize(.small)
                    Text("Zoeken… Trap even, dan wordt de trainer wakker.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if apparatuur.zoekt {
                    Button("Stop met zoeken") { apparatuur.stopMetZoeken() }
                } else {
                    Button("Zoek trainers") { apparatuur.zoek() }
                }
            }
        } header: {
            Text("Trainer")
        }
    }

    // MARK: Rijden

    private var rijden: some View {
        Section("Rijden") {
            Getalveld(
                naam: "FTP", uitleg: "De trainingen rekenen in delen hiervan.",
                waarde: $apparatuur.instellingen.ftp, bereik: Instellingen.ftpBereik, stap: 5)
            Getalveld(
                naam: "Stap bij schakelen", uitleg: "Zo veel verandert één klik het doel.",
                waarde: $apparatuur.instellingen.schakelstap,
                bereik: Instellingen.schakelstapBereik, stap: 1)
            LabeledContent {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Zwaarder: \(Sneltoets.zwaarder.naam)")
                    Text("Lichter: \(Sneltoets.lichter.naam)")
                }
            } label: {
                Text("Sneltoetsen")
                Text("Werken alleen tijdens een rit, en gaan dan voor op andere apps.")
            }
            Getalveld(
                naam: "Maximum vermogen", uitleg: "Het doel komt hier nooit boven.",
                waarde: $apparatuur.instellingen.hoogsteDoel,
                bereik: Instellingen.hoogsteDoelBereik, stap: 50)
        }
    }

    // MARK: Pauze

    private var pauze: some View {
        Section("Pauze") {
            Getalveld(
                naam: "Pauze na niet trappen", uitleg: "Daarna staat de klok stil.",
                waarde: $apparatuur.instellingen.pauzeNa,
                bereik: Instellingen.pauzeNaBereik, stap: 1, eenheid: "s")
            Getalveld(
                naam: "Doel in pauze", uitleg: "Ook na de laatste seconde en na Stop.",
                waarde: $apparatuur.instellingen.rustwatt,
                bereik: Instellingen.rustwattBereik, stap: 5)
            Getalveld(
                naam: "Terug naar het blok", uitleg: "Zo geleidelijk stijgt het doel na een pauze.",
                waarde: $apparatuur.instellingen.terugIn,
                bereik: Instellingen.terugInBereik, stap: 1, eenheid: "s")
        }
    }
}

private struct Getalveld: View {
    let naam: String
    let uitleg: String
    @Binding var waarde: Int
    let bereik: ClosedRange<Int>
    let stap: Int
    var eenheid = "W"

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                TextField(naam, value: $waarde, format: .number.grouping(.never))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 64)
                Text(eenheid).foregroundStyle(.secondary)
                Stepper(naam, value: $waarde, in: bereik, step: stap).labelsHidden()
            }
        } label: {
            Text(naam)
            Text(verbatim: "\(uitleg) \(bereik.lowerBound) tot \(bereik.upperBound) \(eenheid).")
        }
    }
}

/// De naam van de trainer, met een bolletje en de stand eronder.
struct Trainerstand: View {
    let naam: String
    let toestand: Trainertoestand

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

    private var tekst: String {
        switch toestand {
        case .los: "Niet verbonden"
        case .verbinden: "Verbinden…"
        case .verbonden: "Verbonden"
        case .fout(.onbereikbaar): "Niet gevonden. Trap even. RitEiland blijft zoeken."
        case .fout(let fout): fout.uitleg
        }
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
