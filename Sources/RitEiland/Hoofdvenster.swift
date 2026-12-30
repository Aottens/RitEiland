import RitEilandKern
import SwiftUI

/// De lijst met trainingen. Kies er een en klik op Start.
struct Hoofdvenster: View {
    let rijder: Rijder
    @State var gekozen: Int?

    var body: some View {
        HStack(spacing: 0) {
            lijst.frame(width: 250)
            Divider()
            detail.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 720, minHeight: 440)
    }

    private var lijst: some View {
        List(selection: $gekozen) {
            Section("Trainingen") {
                ForEach(Array(rijder.map.trainingen.enumerated()), id: \.offset) { _, training in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(training.naam)
                        Text(training.samenvatting(ftp: rijder.ftp))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
            Section("Controle") {
                VStack(alignment: .leading, spacing: 2) {
                    Text(rijder.trainertest.naam)
                    Text(rijder.trainertest.samenvatting(ftp: rijder.ftp))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
                .tag(plekVanTest)
            }
            if !rijder.map.mislukt.isEmpty {
                Section("Niet te lezen") {
                    ForEach(rijder.map.mislukt, id: \.bestand) { mislukt in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mislukt.bestand)
                            Text(mislukt.reden).font(.caption).foregroundStyle(.secondary)
                        }
                        .selectionDisabled()
                    }
                }
            }
        }
        .disabled(rijder.isBezig)
    }

    /// De trainertest staat na alle trainingen.
    private var plekVanTest: Int { rijder.map.trainingen.count }

    private var keuze: Training? {
        guard let gekozen else { return nil }
        if gekozen == plekVanTest { return rijder.trainertest }
        return rijder.map.trainingen.indices.contains(gekozen)
            ? rijder.map.trainingen[gekozen] : nil
    }

    @ViewBuilder private var detail: some View {
        if let training = rijder.training {
            Ritpaneel(rijder: rijder, training: training)
        } else if let keuze {
            Trainingpaneel(rijder: rijder, training: keuze)
        } else if rijder.map.trainingen.isEmpty {
            ContentUnavailableView(
                "Geen trainingen gevonden", systemImage: "bicycle",
                description: Text("Installeer de app met ./install. Dan komen ze mee."))
        } else {
            ContentUnavailableView(
                "Kies een training", systemImage: "bicycle",
                description: Text(rijder.melding ?? "Klik links op een training."))
        }
    }
}

private struct Trainingpaneel: View {
    let rijder: Rijder
    let training: Training

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Kop(training: training, regel: training.samenvatting(ftp: rijder.ftp))
            Blokkengrafiek(training: training, ftp: rijder.ftp, verstreken: nil)
            Text(training.beschrijving).foregroundStyle(.secondary)
            if training == rijder.trainertest, let uitslag = rijder.testuitslag {
                Uitslagregels(uitslag: uitslag)
            }
            Spacer()
            HStack {
                if let melding = rijder.melding { Text(melding) }
                Spacer()
                Button("Start", systemImage: "play.fill") { rijder.start(training) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            TrainerRegel(apparatuur: rijder.apparatuur)
        }
        .padding(24)
    }
}

private struct Ritpaneel: View {
    let rijder: Rijder
    let training: Training

    var body: some View {
        let stand = rijder.beeld?.stand
        let isKlaar = stand?.isKlaar ?? false
        let wacht = rijder.beeld == nil
        VStack(alignment: .leading, spacing: 16) {
            Kop(training: training, regel: isKlaar
                    ? "Klaar" : wacht ? "Wacht op de trainer…" : "Nog \(minuten(stand)) te gaan")
            Blokkengrafiek(
                training: training, ftp: rijder.ftp,
                verstreken: training.duur - (stand?.resterendInRit ?? training.duur))
            if wacht {
                Text(rijder.isPauze ? "De rit begint in pauze." : "De rit begint zo.")
                    .foregroundStyle(.secondary)
            } else {
                Text("De waardes staan in het eiland, bovenaan je scherm.")
                    .foregroundStyle(.secondary)
            }
            if let fout = rijder.beeld?.trainerfout {
                Label(fout.uitleg, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
            }
            if isKlaar, training == rijder.trainertest, let uitslag = rijder.testuitslag {
                Uitslagregels(uitslag: uitslag)
            }
            Spacer()
            HStack {
                Spacer()
                let isPauze = rijder.isPauze
                Button(
                    isPauze ? "Verder" : "Pauze",
                    systemImage: isPauze ? "play.fill" : "pause.fill",
                    action: rijder.pauzeOfVerder)
                    .disabled(isKlaar)
                Button("Stop", systemImage: "stop.fill", action: rijder.stop)
            }
            .controlSize(.large)
            TrainerRegel(apparatuur: rijder.apparatuur)
        }
        .padding(24)
    }

    private func minuten(_ stand: Ritstand?) -> String {
        let over = stand?.resterendInRit ?? training.duur
        return "\(Int((over / .seconds(60)).rounded(.up))) min"
    }
}

private struct Kop: View {
    let training: Training
    let regel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(training.naam).font(.title2.bold())
            Text(regel).foregroundStyle(.secondary)
        }
    }
}

private struct TrainerRegel: View {
    let apparatuur: Apparatuur

    var body: some View {
        HStack {
            if let trainer = apparatuur.instellingen.trainer {
                Trainerstand(naam: trainer.naam, toestand: apparatuur.toestand)
            } else {
                Label(
                    "Geen trainer gekozen. Een rit loopt op een nagebootste trainer, "
                        + "met verzonnen waardes.",
                    systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            SettingsLink { Text("Instellingen…") }
        }
    }
}

private struct Uitslagregels: View {
    let uitslag: Testuitslag

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Laatste uitslag").font(.headline)
            ForEach(uitslag.blokken, id: \.doel) { blok in
                Label(
                    tekst(blok),
                    systemImage: blok.isGoed ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(blok.isGoed ? .green : .red)
            }
            if uitslag.isNagebootst {
                Text("Gereden op de nagebootste trainer. Dit zegt niets over je eigen trainer.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func tekst(_ blok: Trainertest.Uitslag) -> String {
        guard let gemiddeld = blok.gemiddeld else {
            return "\(blok.doel) W: geen uitslag. Er waren te weinig metingen, of er is geschakeld."
        }
        let getal = gemiddeld.formatted(.number.precision(.fractionLength(1)))
        return "\(blok.doel) W: gemiddeld \(getal) W. \(blok.isGoed ? "Goed" : "Niet goed")."
    }
}

/// De blokken als staven: breder is langer, hoger is zwaarder.
struct Blokkengrafiek: View {
    let training: Training
    let ftp: Int
    /// Leeg als de training niet rijdt.
    let verstreken: Duration?

    var body: some View {
        let watts = training.blokken.map { $0.watt(ftp: ftp) }
        let hoogste = CGFloat(watts.max() ?? 1)
        Canvas { context, maat in
            var x: CGFloat = 0
            for (blok, watt) in zip(training.blokken, watts) {
                let breedte = maat.width * (blok.duur / training.duur)
                let hoogte = maat.height * CGFloat(watt) / hoogste
                let staaf = CGRect(
                    x: x, y: maat.height - hoogte, width: max(1, breedte - 2), height: hoogte)
                context.fill(Path(roundedRect: staaf, cornerRadius: 3), with: .color(.orange))
                x += breedte
            }
            if let verstreken {
                let plek = maat.width * (verstreken / training.duur)
                // Wat al gereden is, wordt lichter.
                context.fill(
                    Path(CGRect(x: 0, y: 0, width: plek, height: maat.height)),
                    with: .color(Color(nsColor: .windowBackgroundColor).opacity(0.65)))
                context.fill(
                    Path(CGRect(x: plek - 1, y: 0, width: 2, height: maat.height)),
                    with: .color(.primary))
            }
        }
        .frame(height: 140)
        .accessibilityLabel("Blokken van \(training.naam)")
        .accessibilityValue(training.samenvatting(ftp: ftp))
    }
}
