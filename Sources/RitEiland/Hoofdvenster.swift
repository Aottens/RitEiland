import AppKit
import RitEilandKern
import Sneltoetsen
import SwiftUI

/// De lijst met trainingen. Kies er een en klik op Start.
struct Hoofdvenster: View {
    enum Keuze: Hashable {
        case meegeleverd(Int)
        /// De naam van het bestand.
        case eigen(String)
        case test
    }

    let rijder: Rijder
    let ontwerpen: Ontwerpenlijst
    @State var gekozen: Keuze?
    @State private var bewerking: Bewerking?
    @State private var teVerwijderen: Ontwerpmap.Bewaard?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                lijst
                Divider()
                Button("Nieuwe training…", systemImage: "plus") {
                    bewerking = Bewerking(ontwerp: .nieuw, bestand: nil)
                }
                .keyboardShortcut("n")
                .disabled(rijder.isBezig)
                .padding(10)
            }
            .frame(width: 250)
            Divider()
            detail.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 720, minHeight: 440)
        // Zolang dit venster open is, sluit macOS het hoofdvenster en de app
        // niet. Een halve training gaat dus niet per ongeluk verloren.
        .sheet(item: $bewerking) { bewerking in
            Trainingmaker(
                bewerking: bewerking, ftp: rijder.ftp,
                grenzen: rijder.apparatuur.instellingen.grenzen
            ) { ontwerp in
                gekozen = .eigen(try ontwerpen.bewaar(ontwerp, als: bewerking.bestand))
            }
        }
        .alert(
            "“\(teVerwijderen?.ontwerp.naam ?? "")” verwijderen?",
            isPresented: .init(
                get: { teVerwijderen != nil }, set: { if !$0 { teVerwijderen = nil } }),
            presenting: teVerwijderen
        ) { bewaard in
            Button("Verwijder", role: .destructive) {
                ontwerpen.verwijder(bewaard.bestand)
            }
            Button("Annuleer", role: .cancel) {}
        } message: { _ in
            Text("De training gaat naar de prullenmand.")
        }
        .alert(
            "Verwijderen is niet gelukt",
            isPresented: .init(
                get: { ontwerpen.verwijderfout != nil },
                set: { if !$0 { ontwerpen.verwijderfout = nil } })
        ) {
        } message: {
            Text(ontwerpen.verwijderfout ?? "")
        }
    }

    private var lijst: some View {
        List(selection: $gekozen) {
            if !ontwerpen.bewaard.isEmpty {
                Section("Eigen trainingen") {
                    ForEach(ontwerpen.bewaard) { bewaard in
                        regel(bewaard.ontwerp.training).tag(Keuze.eigen(bewaard.bestand))
                    }
                }
            }
            if !ontwerpen.mislukt.isEmpty {
                Section("Eigen, niet te lezen") {
                    ForEach(ontwerpen.mislukt, id: \.bestand) { mislukt in
                        VStack(alignment: .leading, spacing: 2) {
                            regel(mislukt)
                            Button("Toon in Finder") { ontwerpen.toonInFinder(mislukt.bestand) }
                                .buttonStyle(.link)
                                .font(.caption)
                        }
                        .selectionDisabled()
                    }
                }
            }
            Section("Trainingen") {
                ForEach(Array(rijder.map.trainingen.enumerated()), id: \.offset) { nummer, training in
                    regel(training).tag(Keuze.meegeleverd(nummer))
                }
            }
            Section("Controle") {
                regel(rijder.trainertest).tag(Keuze.test)
            }
            if !rijder.map.mislukt.isEmpty {
                Section("Niet te lezen") {
                    ForEach(rijder.map.mislukt, id: \.bestand) { mislukt in
                        regel(mislukt).selectionDisabled()
                    }
                }
            }
        }
        .disabled(rijder.isBezig)
    }

    private func regel(_ training: Training) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(training.naam)
            Text(training.samenvatting(ftp: rijder.ftp))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    private func regel(_ mislukt: Trainingenmap.Mislukt) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(mislukt.bestand)
            Text(mislukt.reden).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var eigenKeuze: Ontwerpmap.Bewaard? {
        guard case .eigen(let bestand) = gekozen else { return nil }
        return ontwerpen.bewaard.first { $0.bestand == bestand }
    }

    private var keuze: Training? {
        switch gekozen {
        case nil: nil
        case .test: rijder.trainertest
        case .eigen: eigenKeuze?.ontwerp.training
        case .meegeleverd(let nummer):
            rijder.map.trainingen.indices.contains(nummer) ? rijder.map.trainingen[nummer] : nil
        }
    }

    @ViewBuilder private var detail: some View {
        if let training = rijder.training {
            Ritpaneel(rijder: rijder, training: training)
        } else if let keuze {
            Trainingpaneel(rijder: rijder, training: keuze) {
                if let eigen = eigenKeuze {
                    Button("Wijzig…", systemImage: "pencil") {
                        bewerking = Bewerking(ontwerp: eigen.ontwerp, bestand: eigen.bestand)
                    }
                    Button("Verwijder…", systemImage: "trash") { teVerwijderen = eigen }
                }
            }
        } else if rijder.map.trainingen.isEmpty, ontwerpen.bewaard.isEmpty {
            ContentUnavailableView(
                "Geen trainingen gevonden", systemImage: "bicycle",
                description: Text("Installeer de app met ./install. Dan komen ze mee."))
        } else {
            VStack {
                ContentUnavailableView(
                    "Kies een training", systemImage: "bicycle",
                    description: Text(rijder.melding ?? "Klik links op een training."))
                Bewaarregels(rijder: rijder).padding(24)
            }
        }
    }
}

private struct Trainingpaneel<Knoppen: View>: View {
    let rijder: Rijder
    let training: Training
    /// Extra knoppen naast Start.
    @ViewBuilder let knoppen: Knoppen

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Kop(training: training, regel: training.samenvatting(ftp: rijder.ftp))
            Blokkengrafiek(training: training, ftp: rijder.ftp, verstreken: nil)
            Text(training.beschrijving).foregroundStyle(.secondary)
            if training == rijder.trainertest, let uitslag = rijder.testuitslag {
                Uitslagregels(uitslag: uitslag)
            }
            Spacer()
            Bewaarregels(rijder: rijder)
            HStack {
                if let melding = rijder.melding { Text(melding) }
                Spacer()
                knoppen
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
                verstreken: training.duur - (stand?.resterendInRit ?? training.duur),
                // Met een melding erbij past niet alles in het kleinste venster.
                hoogte: (rijder.logfout == nil && rijder.bewaarfout == nil
                    && rijder.herstelfout == nil ? 140 : 80)
                    - (rijder.apparatuur.instellingen.hartslagmeter == nil ? 0 : 20)
                    // Een shifter erbij is ook een regel. Zo blijft er altijd een grafiek over.
                    - 20 * CGFloat(min(rijder.apparatuur.instellingen.shifters.count, 2)))
            if wacht {
                Text(rijder.isZelfGepauzeerd ? "De rit begint in pauze." : "De rit begint zo.")
                    .foregroundStyle(.secondary)
            } else {
                uitleg(rijder.beeld?.pauze)
            }
            if !isKlaar { Schakelregels(bezet: rijder.bezetteToetsen) }
            // Is hij weg, dan staat dat er al.
            if let fout = rijder.beeld?.trainerfout, rijder.beeld?.pauze != .trainerWeg {
                Label(fout.uitleg, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
            }
            if isKlaar, training == rijder.trainertest, let uitslag = rijder.testuitslag {
                Uitslagregels(uitslag: uitslag)
            }
            Spacer()
            // Tijdens de rit gaat een .fit nog over een vorige rit.
            Bewaarregels(rijder: rijder, metRit: isKlaar)
            HStack {
                Spacer()
                let isPauze = rijder.isZelfGepauzeerd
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

    @ViewBuilder private func uitleg(_ pauze: Pauzereden?) -> some View {
        switch pauze {
        case nil:
            Text("De waardes staan in het eiland, bovenaan je scherm.")
                .foregroundStyle(.secondary)
        case .zelf:
            Label("Pauze. Klik op Verder om door te gaan.", systemImage: "pause.fill")
        case .nietGetrapt:
            Label("Je trapt niet. De rit gaat verder zodra je trapt.", systemImage: "pause.fill")
        case .trainerWeg:
            Label(
                "De trainer is weg. De rit staat stil en RitEiland verbindt vanzelf opnieuw.",
                systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
        }
    }

    private func minuten(_ stand: Ritstand?) -> String {
        let over = stand?.resterendInRit ?? training.duur
        return "\(Int((over / .seconds(60)).rounded(.up))) min"
    }
}

/// Welke toetsen er tijdens de rit schakelen, en welke niet lukken.
private struct Schakelregels: View {
    let bezet: Set<Sneltoets>

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Schakelen").font(.headline)
            regel("Zwaarder", .zwaarder)
            regel("Lichter", .lichter)
            Text(
                bezet.isEmpty
                    ? "Werkt ook als een andere app vooraan staat. Herstel in het eiland zet het verschil op 0 W."
                    : "In gebruik bij macOS of een andere app. Schakel met de knoppen in het eiland.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func regel(_ naam: String, _ toets: Sneltoets) -> some View {
        if bezet.contains(toets) {
            Label(
                "\(naam): \(toets.naam) is al bezet",
                systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
        } else {
            Text("\(naam): \(toets.naam)")
        }
    }
}

/// Waar de laatste rit staat, of waarom hij niet is bewaard.
private struct Bewaarregels: View {
    let rijder: Rijder
    var metRit = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if metRit, let rit = rijder.bewaard {
                HStack {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Bewaard: \(rit.plek.lastPathComponent)")
                            Text("In " + map(van: rit))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    } icon: {
                        Image(systemName: "checkmark.circle")
                    }
                    Spacer()
                    Button("Toon in Finder") { toonInFinder(rit.plek) }
                }
                if rit.isNagebootst {
                    Text("Gereden op de nagebootste trainer. Vermogen en cadans zijn verzonnen.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if let fout = rijder.logfout { regel(fout) }
            if let fout = rijder.bewaarfout {
                HStack {
                    regel(fout)
                    Spacer()
                    Button("Probeer opnieuw") { rijder.bewaarOpnieuw() }
                }
            }
            if let fout = rijder.herstelfout { regel(fout) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func regel(_ fout: String) -> some View {
        Label(fout, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.red)
            .lineLimit(3)
            .help(fout)
    }

    private func map(van rit: BewaardeRit) -> String {
        (rit.plek.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
    }

    private func toonInFinder(_ plek: URL) {
        // Is het bestand verplaatst, toon dan de map.
        NSWorkspace.shared.activateFileViewerSelecting([
            FileManager.default.fileExists(atPath: plek.path)
                ? plek : plek.deletingLastPathComponent()
        ])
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
            VStack(alignment: .leading, spacing: 4) {
                if let trainer = apparatuur.instellingen.trainer {
                    Trainerstand(naam: trainer.naam, toestand: apparatuur.toestand)
                } else {
                    Label(
                        "Geen trainer gekozen. Een rit loopt op een nagebootste trainer, "
                            + "met verzonnen vermogen en cadans.",
                        systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let meter = apparatuur.instellingen.hartslagmeter {
                    Hartslagregel(naam: meter.naam, apparatuur: apparatuur)
                }
                ForEach(apparatuur.instellingen.shifters) { shifter in
                    Shifterregel(
                        naam: shifter.naam,
                        toestand: apparatuur.shiftertoestanden[shifter.id] ?? .los)
                }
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
            return "\(blok.doel) W: geen uitslag. Er waren te weinig metingen, of er is geschakeld of gepauzeerd."
        }
        let getal = gemiddeld.formatted(.number.precision(.fractionLength(1)))
        return "\(blok.doel) W: gemiddeld \(getal) W. \(blok.isGoed ? "Goed" : "Niet goed")."
    }
}

/// De blokken als staven: breder is langer, hoger is zwaarder. Een opbouw loopt schuin.
struct Blokkengrafiek: View {
    let training: Training
    let ftp: Int
    /// Leeg als de training niet rijdt.
    let verstreken: Duration?
    var hoogte: CGFloat = 140

    var body: some View {
        let watts = training.blokken.map { ($0.watt(ftp: ftp), $0.eindwatt(ftp: ftp)) }
        let hoogste = CGFloat(watts.map { max($0.0, $0.1) }.max() ?? 1)
        Canvas { context, maat in
            var x: CGFloat = 0
            for (blok, (begin, eind)) in zip(training.blokken, watts) {
                let breedte = maat.width * (blok.duur / training.duur)
                let rechts = x + max(1, breedte - 2)
                let top = { (watt: Int) in maat.height * CGFloat(watt) / hoogste }
                var staaf = Path()
                if begin == eind {
                    staaf.addRoundedRect(
                        in: CGRect(
                            x: x, y: maat.height - top(begin), width: rechts - x,
                            height: top(begin)),
                        cornerSize: CGSize(width: 3, height: 3))
                } else {
                    staaf.addLines([
                        CGPoint(x: x, y: maat.height),
                        CGPoint(x: x, y: maat.height - top(begin)),
                        CGPoint(x: rechts, y: maat.height - top(eind)),
                        CGPoint(x: rechts, y: maat.height),
                    ])
                }
                context.fill(staaf, with: .color(.orange))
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
        .frame(height: hoogte)
        .accessibilityLabel("Blokken van \(training.naam)")
        .accessibilityValue(training.samenvatting(ftp: ftp))
    }
}
