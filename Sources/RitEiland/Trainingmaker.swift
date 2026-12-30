import RitEilandKern
import SwiftUI

/// Een training die open staat om te wijzigen.
struct Bewerking: Identifiable {
    let id = UUID()
    let ontwerp: Ontwerp
    /// Leeg bij een nieuwe training.
    let bestand: String?
}

extension Bouwblok {
    static var nieuw: Bouwblok { Bouwblok(seconden: 300, vermogen: 60, eenheid: .procent) }
}

extension Ontwerp {
    static var nieuw: Ontwerp { Ontwerp(naam: "", onderdelen: [.los(.nieuw)]) }
}

extension Binding {
    /// Eén regel uit een rij. Een veld kan nog iets vragen als zijn regel net weg
    /// is. Zoeken op plek zou dan de app laten vastlopen.
    fileprivate func regel<Regel: Identifiable>(_ regel: Regel) -> Binding<Regel>
    where Value == [Regel] {
        Binding<Regel>(
            get: { wrappedValue.first { $0.id == regel.id } ?? regel },
            set: { nieuw in
                if let plek = wrappedValue.firstIndex(where: { $0.id == regel.id }) {
                    wrappedValue[plek] = nieuw
                }
            })
    }
}

/// Het venster om een training te maken of te wijzigen.
struct Trainingmaker: View {
    let bewerking: Bewerking
    let ftp: Int
    let grenzen: Vermogensgrenzen
    let bewaar: (Ontwerp) throws -> Void

    @Environment(\.dismiss) private var sluit
    @State private var ontwerp: Ontwerp
    @State private var invoerfout: String?
    @State private var bewaarfout: String?
    @State private var vraagtWeggooien = false

    init(
        bewerking: Bewerking, ftp: Int, grenzen: Vermogensgrenzen,
        bewaar: @escaping (Ontwerp) throws -> Void
    ) {
        self.bewerking = bewerking
        self.ftp = ftp
        self.grenzen = grenzen
        self.bewaar = bewaar
        _ontwerp = State(initialValue: bewerking.ontwerp)
    }

    var body: some View {
        VStack(spacing: 0) {
            kop.padding(20)
            Divider()
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(ontwerp.onderdelen) { onderdeel in
                        Onderdeelkaart(
                            onderdeel: $ontwerp.onderdelen.regel(onderdeel), ftp: ftp, grenzen: grenzen,
                            menu: Regelmenu(rij: $ontwerp.onderdelen, regel: onderdeel) { $0.kopie })
                    }
                }
                .padding(20)
            }
            Divider()
            voet.padding(20)
        }
        .frame(minWidth: 700, minHeight: 560)
        .onPreferenceChange(Invoerfout.self) { invoerfout = $0 }
        .interactiveDismissDisabled()
        .alert("Wijzigingen weggooien?", isPresented: $vraagtWeggooien) {
            Button("Gooi weg", role: .destructive) { sluit() }
            Button("Ga verder", role: .cancel) {}
        } message: {
            Text("Wat je hebt gewijzigd, is nog niet bewaard.")
        }
        .alert(
            "Bewaren is niet gelukt",
            isPresented: .init(get: { bewaarfout != nil }, set: { if !$0 { bewaarfout = nil } })
        ) {
        } message: {
            Text(bewaarfout ?? "")
        }
    }

    private var kop: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Naam van de training", text: $ontwerp.naam)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
            Blokkengrafiek(training: ontwerp.training, ftp: ftp, verstreken: nil, hoogte: 90)
            Text("\(ontwerp.training.samenvatting(ftp: ftp)) · FTP \(ftp) W")
                .foregroundStyle(.secondary)
        }
    }

    private var voet: some View {
        HStack {
            Button("Blok", systemImage: "plus") { ontwerp.onderdelen.append(.los(.nieuw)) }
            Button("Herhaling", systemImage: "repeat") {
                ontwerp.onderdelen.append(
                    .herhaling(
                        5,
                        [
                            Bouwblok(seconden: 120, vermogen: 90, eenheid: .procent),
                            Bouwblok(seconden: 120, vermogen: 50, eenheid: .procent),
                        ]))
            }
            Spacer()
            if let fout = invoerfout ?? ontwerp.fout?.localizedDescription {
                Text(fout).foregroundStyle(.secondary)
            }
            Button("Annuleer", role: .cancel) {
                if ontwerp == bewerking.ontwerp, invoerfout == nil { sluit() } else { vraagtWeggooien = true }
            }
            .keyboardShortcut(.cancelAction)
            Button("Bewaar") {
                do {
                    try bewaar(ontwerp)
                    sluit()
                } catch {
                    bewaarfout = error.localizedDescription
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut("s")
            .disabled(invoerfout != nil || ontwerp.fout != nil)
        }
        .controlSize(.large)
    }
}

/// Een los blok, of een herhaling met blokken erin.
private struct Onderdeelkaart: View {
    @Binding var onderdeel: Onderdeel
    let ftp: Int
    let grenzen: Vermogensgrenzen
    let menu: Regelmenu<Onderdeel>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if onderdeel.isHerhaling {
                HStack {
                    Image(systemName: "repeat").foregroundStyle(.secondary)
                    Text("Herhaal")
                    Invoerveld.getal(
                        "Aantal keer", $onderdeel.keer, bereik: Onderdeel.keerBereik)
                    Text("keer")
                    Spacer()
                    Button("Blok erbij", systemImage: "plus") {
                        onderdeel.blokken.append(.nieuw)
                    }
                    .buttonStyle(.borderless)
                    menu
                }
                ForEach(onderdeel.blokken) { blok in
                    Blokregel(blok: $onderdeel.blokken.regel(blok), ftp: ftp, grenzen: grenzen) {
                        Regelmenu(
                            rij: $onderdeel.blokken, regel: blok,
                            // Een herhaling zonder blokken kan niet.
                            magWeg: onderdeel.blokken.count > 1
                        ) { $0.kopie }
                    }
                    .padding(.leading, 24)
                }
            } else {
                ForEach(onderdeel.blokken) { blok in
                    Blokregel(blok: $onderdeel.blokken.regel(blok), ftp: ftp, grenzen: grenzen) { menu }
                }
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 8))
    }
}

private struct Blokregel<Menu: View>: View {
    @Binding var blok: Bouwblok
    let ftp: Int
    let grenzen: Vermogensgrenzen
    @ViewBuilder let menu: Menu

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Invoerveld.duur($blok.seconden)
                Text("min").foregroundStyle(.secondary)
                Invoerveld.getal("Vermogen", $blok.vermogen, bereik: blok.eenheid.bereik)
                    .padding(.leading, 12)
                if blok.eindvermogen != nil {
                    Text("naar")
                    Invoerveld.getal(
                        "Vermogen aan het eind", eindvermogen, bereik: blok.eenheid.bereik)
                }
                Picker("Eenheid", selection: eenheid) {
                    Text("% FTP").tag(Bouwblok.Eenheid.procent)
                    Text("W").tag(Bouwblok.Eenheid.watt)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Toggle("Op- of afbouw", isOn: loopt).padding(.leading, 12)
                Spacer()
                if blok.eenheid == .procent {
                    Text(watts).monospacedDigit().foregroundStyle(.secondary)
                }
                menu
            }
            if let waarschuwing = blok.waarschuwing(ftp: ftp, grenzen: grenzen) {
                Label(waarschuwing, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var watts: String {
        let begin = blok.blok.watt(ftp: ftp)
        let eind = blok.blok.eindwatt(ftp: ftp)
        return blok.eindvermogen == nil ? "\(begin) W" : "\(begin) naar \(eind) W"
    }

    private var eenheid: Binding<Bouwblok.Eenheid> {
        Binding(get: { blok.eenheid }, set: { blok.wissel(naar: $0, ftp: ftp) })
    }

    private var eindvermogen: Binding<Int> {
        Binding(
            get: { blok.eindvermogen ?? blok.vermogen },
            set: { if blok.eindvermogen != nil { blok.eindvermogen = $0 } })
    }

    private var loopt: Binding<Bool> {
        Binding(
            get: { blok.eindvermogen != nil },
            set: { blok.eindvermogen = $0 ? blok.eenheid.binnen(blok.vermogen + 25) : nil })
    }
}

/// Omhoog, omlaag, kopiëren en verwijderen voor één regel uit een rij.
private struct Regelmenu<Regel: Identifiable>: View {
    @Binding var rij: [Regel]
    let regel: Regel
    var magWeg = true
    let kopieer: (Regel) -> Regel

    var body: some View {
        Menu("Meer", systemImage: "ellipsis.circle") {
            Button("Omhoog", systemImage: "arrow.up") { rij.verplaats(regel.id, met: -1) }
                .disabled(rij.first?.id == regel.id)
            Button("Omlaag", systemImage: "arrow.down") { rij.verplaats(regel.id, met: 1) }
                .disabled(rij.last?.id == regel.id)
            Button("Kopieer", systemImage: "plus.square.on.square") {
                rij.voegToe(kopieer(regel), na: regel.id)
            }
            Divider()
            Button("Verwijder", systemImage: "trash", role: .destructive) {
                rij.removeAll { $0.id == regel.id }
            }
            .disabled(!magWeg)
        }
        .labelStyle(.iconOnly)
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// De melding van een veld met een ongeldige tekst. Zolang die er is, kan Bewaar niet.
struct Invoerfout: PreferenceKey {
    static let defaultValue: String? = nil
    static func reduce(value: inout String?, nextValue: () -> String?) {
        value = value ?? nextValue()
    }
}

/// Een veld dat elke toets meteen verwerkt.
///
/// Een klik op Bewaar haalt op de Mac de cursor niet uit een veld. Een gewoon
/// getalveld geeft het getypte getal dan niet door. Is de tekst ongeldig, dan
/// blijft hij rood staan: stil iets anders bewaren mag nooit.
struct Invoerveld: View {
    let naam: String
    @Binding var waarde: Int
    let bereik: ClosedRange<Int>
    let breedte: CGFloat
    /// Leeg als de tekst niets betekent.
    let lees: (String) -> Int?
    let schrijf: (Int) -> String

    @State private var tekst: String

    private init(
        _ naam: String, _ waarde: Binding<Int>, bereik: ClosedRange<Int>, breedte: CGFloat,
        lees: @escaping (String) -> Int?, schrijf: @escaping (Int) -> String
    ) {
        self.naam = naam
        _waarde = waarde
        self.bereik = bereik
        self.breedte = breedte
        self.lees = lees
        self.schrijf = schrijf
        _tekst = State(initialValue: schrijf(waarde.wrappedValue))
    }

    static func getal(
        _ naam: String, _ waarde: Binding<Int>, bereik: ClosedRange<Int>
    ) -> Invoerveld {
        Invoerveld(
            naam, waarde, bereik: bereik, breedte: 52,
            lees: { Int($0.trimmingCharacters(in: .whitespaces)) }, schrijf: { String($0) })
    }

    static func duur(_ waarde: Binding<Int>) -> Invoerveld {
        Invoerveld(
            "Duur", waarde, bereik: Bouwblok.duurBereik, breedte: 64, lees: Duurtekst.lees,
            schrijf: Duurtekst.schrijf)
    }

    private var gelezen: Int? { lees(tekst).flatMap { bereik.contains($0) ? $0 : nil } }

    var body: some View {
        TextField(naam, text: $tekst)
            .labelsHidden()
            .multilineTextAlignment(.trailing)
            .textFieldStyle(.roundedBorder)
            .monospacedDigit()
            .foregroundStyle(gelezen == nil ? .red : .primary)
            .frame(width: breedte)
            .preference(
                key: Invoerfout.self,
                value: gelezen == nil
                    ? "\(naam): vul \(schrijf(bereik.lowerBound)) tot \(schrijf(bereik.upperBound)) in."
                    : nil)
            .onChange(of: tekst) {
                if let gelezen, gelezen != waarde { waarde = gelezen }
            }
            // Bijvoorbeeld na het wisselen van eenheid.
            .onChange(of: waarde) {
                if gelezen != waarde { tekst = schrijf(waarde) }
            }
    }
}
