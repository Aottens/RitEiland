import RitEilandKern
import SwiftUI

/// De maat van de camera-uitsparing, in punten.
public struct Uitsparing: Equatable, Sendable {
    public let breedte: CGFloat
    public let hoogte: CGFloat
    /// Een nep-uitsparing tekent zelf een camera, omdat het scherm er geen heeft.
    public let isNep: Bool

    public init(breedte: CGFloat, hoogte: CGFloat, isNep: Bool) {
        self.breedte = breedte
        self.hoogte = hoogte
        self.isNep = isNep
    }

    /// Verzonnen maat voor schermen zonder uitsparing. De maat van een echte
    /// uitsparing komt van macOS en hoort nooit in de code te staan.
    public static let nep = Uitsparing(breedte: 180, hoogte: 34, isNep: true)
}

/// Het zwarte eiland: links en rechts waardes, in het midden niets.
public struct EilandView: View {
    let waardes: EilandWaardes
    let uitsparing: Uitsparing

    public init(waardes: EilandWaardes, uitsparing: Uitsparing) {
        self.waardes = waardes
        self.uitsparing = uitsparing
    }

    /// Beide kanten zijn even breed, zodat de camera precies in het midden zit.
    static let breedtePerKant: CGFloat = 176

    public var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 0) {
                Waarde(naam: "doel", tekst: waardes.doelTekst, extra: waardes.verschilTekst)
                Waarde(naam: "gemeten", tekst: waardes.gemetenTekst)
            }
            .frame(width: Self.breedtePerKant)

            midden.frame(width: uitsparing.breedte)

            HStack(spacing: 0) {
                Waarde(naam: "cadans", tekst: waardes.cadansTekst)
                Waarde(naam: "hartslag", tekst: waardes.hartslagTekst)
                Waarde(naam: "resterend", tekst: waardes.resterendTekst)
            }
            .frame(width: Self.breedtePerKant)
        }
        .frame(height: uitsparing.hoogte)
        .background(
            .black,
            in: UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12))
        .environment(\.colorScheme, .dark)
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
}

private struct Waarde: View {
    let naam: String
    let tekst: String
    var extra: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 3) {
                Text(tekst).foregroundStyle(.white)
                if let extra {
                    Text(extra).font(.system(size: 10, weight: .semibold)).foregroundStyle(.orange)
                }
            }
            .font(.system(size: 14, weight: .semibold).monospacedDigit())
            Text(naam)
                .font(.system(size: 9))
                .foregroundStyle(Color(white: 0.65))
        }
        .lineLimit(1)
        .fixedSize()
        .frame(maxWidth: .infinity)
    }
}
