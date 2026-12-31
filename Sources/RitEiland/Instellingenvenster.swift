import RitEilandKern
import Sneltoetsen
import SwiftUI

/// Trainer, hartslagmeter, shifters, FTP, stapgrootte en maximum. Elke wijziging is meteen bewaard.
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
                hartslagmeter
                shifters
                rijden
                pauze
            }
            .disabled(rijder.isBezig)
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 720)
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
                        Text("Een rit loopt nu op een nagebootste trainer, met verzonnen vermogen en cadans.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "circle.dashed").foregroundStyle(.secondary)
                }
            }
            Zoekregels(
                lijst: apparatuur.trainers, gekozen: [apparatuur.instellingen.trainer].compactMap(\.self),
                knop: "Zoek trainers", tip: "Trap even, dan wordt de trainer wakker.",
                kies: apparatuur.kies)
        } header: {
            Text("Trainer")
        }
    }

    // MARK: Hartslagmeter

    private var hartslagmeter: some View {
        Section("Hartslagmeter") {
            if let gekozen = apparatuur.instellingen.hartslagmeter {
                HStack {
                    Hartslagstand(naam: gekozen.naam, apparatuur: apparatuur)
                    Spacer()
                    Button("Vergeet") { apparatuur.vergeetHartslagmeter() }
                }
            } else {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Geen hartslagmeter gekozen")
                        Text("Dat hoeft niet. In het eiland staat dan een streepje.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "circle.dashed").foregroundStyle(.secondary)
                }
            }
            Zoekregels(
                lijst: apparatuur.hartslagmeters,
                gekozen: [apparatuur.instellingen.hartslagmeter].compactMap(\.self),
                knop: "Zoek hartslagmeters",
                tip: "Doe de band om, of zet op je horloge het delen van je hartslag aan.",
                kies: apparatuur.kiesHartslagmeter)
        }
    }

    // MARK: Shifters

    private var shifters: some View {
        Section {
            ForEach(apparatuur.instellingen.shifters) { gekozen in
                let toestand = apparatuur.shiftertoestanden[gekozen.id] ?? .los
                HStack {
                    Shifterstand(naam: gekozen.naam, toestand: toestand)
                    Spacer()
                    if toestand == .ontgrendelen {
                        Button("Opnieuw") { apparatuur.kiesShifter(gekozen) }
                    }
                    Button("Vergeet") { apparatuur.vergeetShifter(gekozen) }
                }
            }
            if apparatuur.instellingen.shifters.isEmpty {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Geen shifter gekozen")
                        Text("Dat hoeft niet. Schakelen kan ook met de sneltoetsen en in het eiland.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "circle.dashed").foregroundStyle(.secondary)
                }
            }
            Zoekregels(
                lijst: apparatuur.shifters, gekozen: apparatuur.instellingen.shifters,
                knop: "Zoek shifters",
                tip: "Druk op een knop van je Zwift Click of Zwift Play. Sluit de apps van Zwift.",
                kies: apparatuur.kiesShifter)
        } header: {
            Text("Shifters")
        } footer: {
            Text(
                "Zwift Click, eerste versie: + is zwaarder, − is lichter. "
                    + "Zwift Play: de schakelknop rechts is zwaarder, links is lichter. "
                    + "Kies links en rechts allebei als ze apart in de lijst staan. "
                    + "Werkt alleen tijdens een rit.")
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

/// Wat er is gevonden, en de knop om te zoeken.
private struct Zoekregels: View {
    let lijst: Zoeklijst
    let gekozen: [GevondenApparaat]
    let knop: String
    let tip: String
    let kies: (GevondenApparaat) -> Void

    var body: some View {
        ForEach(lijst.gevonden.filter { nieuw in !gekozen.contains { $0.id == nieuw.id } }) { gevonden in
            LabeledContent(gevonden.naam) {
                Button("Kies") { kies(gevonden) }
            }
        }
        HStack {
            if let fout = lijst.fout {
                Text(fout.uitleg).foregroundStyle(.red)
            } else if lijst.zoekt {
                ProgressView().controlSize(.small)
                Text("Zoeken… \(tip)").foregroundStyle(.secondary)
            }
            Spacer()
            if lijst.zoekt {
                Button("Stop met zoeken") { lijst.stop() }
            } else {
                Button(knop) { lijst.zoek() }
            }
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
