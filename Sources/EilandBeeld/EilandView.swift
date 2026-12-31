import RitEilandKern
import SwiftUI

/// Wat er gebeurt bij een klik in het opengeklapte eiland.
@MainActor
public struct EilandActies {
    public let lichter: () -> Void
    public let zwaarder: () -> Void
    /// Het verschil door schakelen terug naar 0 W.
    public let naarNul: () -> Void
    public let pauzeOfVerder: () -> Void
    public let stop: () -> Void

    public init(
        lichter: @escaping () -> Void, zwaarder: @escaping () -> Void,
        naarNul: @escaping () -> Void,
        pauzeOfVerder: @escaping () -> Void, stop: @escaping () -> Void
    ) {
        self.lichter = lichter
        self.zwaarder = zwaarder
        self.naarNul = naarNul
        self.pauzeOfVerder = pauzeOfVerder
        self.stop = stop
    }

    public static let geen = EilandActies(
        lichter: {}, zwaarder: {}, naarNul: {}, pauzeOfVerder: {}, stop: {})
}

/// Het zwarte eiland: links en rechts waardes, in het midden niets.
/// Opengeklapt staan er knoppen onder.
public struct EilandView: View {
    let waardes: EilandWaardes
    let uitsparing: Uitsparing
    let isOpen: Bool
    let pauze: Pauzereden?
    let acties: EilandActies

    public init(
        waardes: EilandWaardes, uitsparing: Uitsparing,
        isOpen: Bool = false, pauze: Pauzereden? = nil, acties: EilandActies = .geen
    ) {
        self.waardes = waardes
        self.uitsparing = uitsparing
        self.isOpen = isOpen
        self.pauze = pauze
        self.acties = acties
    }

    /// Beide kanten zijn even breed, zodat de camera precies in het midden zit.
    static let breedtePerKant: CGFloat = 190
    static let hoogteKnoppen: CGFloat = 44

    /// De maat van het hele eiland, ook te gebruiken voor het venster eromheen.
    public static func maat(uitsparing: Uitsparing, isOpen: Bool) -> CGSize {
        CGSize(
            width: uitsparing.breedte + 2 * breedtePerKant,
            height: uitsparing.hoogte + (isOpen ? hoogteKnoppen : 0))
    }

    public var body: some View {
        let maat = Self.maat(uitsparing: uitsparing, isOpen: isOpen)
        VStack(spacing: 0) {
            balk.frame(height: uitsparing.hoogte)
            if isOpen {
                knoppen.frame(height: Self.hoogteKnoppen)
            }
        }
        .frame(width: maat.width, height: maat.height)
        .background(
            .black,
            in: UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12))
        .environment(\.colorScheme, .dark)
    }

    private var redentekst: String? {
        switch pauze {
        case nil: nil
        case .zelf: "pauze"
        case .nietGetrapt: "niet getrapt"
        case .trainerWeg: "trainer weg"
        }
    }

    private var balk: some View {
        // Bij een lage uitsparing krimpt de tekst mee, zodat alles erin past.
        let schaal = min(1, uitsparing.hoogte / Uitsparing.nep.hoogte)
        return HStack(spacing: 0) {
            HStack(spacing: 0) {
                Waarde(
                    naam: waardes.volgendTekst ?? "doel", tekst: waardes.doelTekst,
                    extra: waardes.verschilTekst, naamValtOp: waardes.volgendTekst != nil,
                    schaal: schaal)
                Waarde(
                    naam: redentekst ?? "gemeten", tekst: waardes.gemetenTekst,
                    naamValtOp: pauze != nil, schaal: schaal)
            }
            .frame(width: Self.breedtePerKant)

            midden.frame(width: uitsparing.breedte)

            HStack(spacing: 0) {
                Waarde(naam: "cadans", tekst: waardes.cadansTekst, schaal: schaal)
                Waarde(naam: "hartslag", tekst: waardes.hartslagTekst, schaal: schaal)
                Waarde(
                    naam: waardes.isKlaar ? "klaar" : "resterend", tekst: waardes.resterendTekst,
                    naamValtOp: waardes.isKlaar, schaal: schaal)
            }
            .frame(width: Self.breedtePerKant)
        }
    }

    @ViewBuilder private var midden: some View {
        if uitsparing.isNep {
            Circle()
                .fill(Color(white: 0.10))
                .overlay(Circle().stroke(Color(white: 0.22), lineWidth: 1))
                .frame(width: 10, height: 10)
        } else {
            Color.clear
        }
    }

    private var knoppen: some View {
        HStack(spacing: 8) {
            Button("Lichter", systemImage: "minus", action: acties.lichter)
            Button("Zwaarder", systemImage: "plus", action: acties.zwaarder)
            // Staat er altijd: anders verspringen de knoppen onder de muis.
            Button("Herstel", systemImage: "arrow.uturn.backward", action: acties.naarNul)
                .disabled(waardes.verschil == 0)
                .accessibilityLabel("Verschil terug naar 0 W")
            Button(
                pauze == .zelf ? "Verder" : "Pauze",
                systemImage: pauze == .zelf ? "play.fill" : "pause.fill",
                action: acties.pauzeOfVerder)
            Button("Stop", systemImage: "stop.fill", action: acties.stop)
        }
        .buttonStyle(Eilandknop())
        .padding(.horizontal, 12)
    }
}

private struct Eilandknop: ButtonStyle {
    @Environment(\.isEnabled) private var isTeGebruiken

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.titleAndIcon)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(isTeGebruiken ? .white : Color(white: 0.5))
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(Color(white: configuration.isPressed ? 0.42 : 0.22), in: Capsule())
            .contentShape(Capsule())
    }
}

private struct Waarde: View {
    let naam: String
    let tekst: String
    var extra: String?
    var naamValtOp = false
    let schaal: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 3) {
                Text(tekst).foregroundStyle(.white)
                if let extra {
                    Text(extra)
                        .font(.system(size: 10 * schaal, weight: .semibold))
                        .foregroundStyle(.orange)
                }
            }
            .font(.system(size: 14 * schaal, weight: .semibold).monospacedDigit())
            Text(naam)
                .font(.system(size: 9 * schaal, weight: naamValtOp ? .semibold : .regular))
                .foregroundStyle(naamValtOp ? .orange : Color(white: 0.65))
        }
        .lineLimit(1)
        .fixedSize()
        .frame(maxWidth: .infinity)
    }
}
