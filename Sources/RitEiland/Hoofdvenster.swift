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

    @ViewBuilder private var detail: some View {
        if let training = rijder.training {
            Ritpaneel(rijder: rijder, training: training)
        } else if let gekozen, rijder.map.trainingen.indices.contains(gekozen) {
            let training = rijder.map.trainingen[gekozen]
            Trainingpaneel(training: training, ftp: rijder.ftp, melding: rijder.melding) {
                rijder.start(training)
            }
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
    let training: Training
    let ftp: Int
    let melding: String?
    let start: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Kop(training: training, regel: training.samenvatting(ftp: ftp))
            Blokkengrafiek(training: training, ftp: ftp, verstreken: nil)
            Text(training.beschrijving).foregroundStyle(.secondary)
            Spacer()
            HStack {
                if let melding { Text(melding) }
                Spacer()
                Button("Start", systemImage: "play.fill", action: start)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            TrainerRegel()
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
        VStack(alignment: .leading, spacing: 16) {
            Kop(training: training, regel: isKlaar ? "Klaar" : "Nog \(minuten(stand)) te gaan")
            Blokkengrafiek(
                training: training, ftp: rijder.ftp,
                verstreken: training.duur - (stand?.resterendInRit ?? training.duur))
            Text("De waardes staan in het eiland, bovenaan je scherm.")
                .foregroundStyle(.secondary)
            Spacer()
            HStack {
                Spacer()
                let isPauze = rijder.beeld?.isPauze ?? false
                Button(
                    isPauze ? "Verder" : "Pauze",
                    systemImage: isPauze ? "play.fill" : "pause.fill",
                    action: rijder.pauzeOfVerder)
                    .disabled(isKlaar)
                Button("Stop", systemImage: "stop.fill", action: rijder.stop)
            }
            .controlSize(.large)
            TrainerRegel()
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
    var body: some View {
        Label(
            "Er is nog geen echte trainer. De rit loopt op een nagebootste trainer.",
            systemImage: "info.circle")
            .font(.caption)
            .foregroundStyle(.secondary)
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
