import CoreGraphics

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

/// Waar het eiland op een scherm hoort. Rekent alleen, zodat het zonder echt
/// scherm te testen is. De oorsprong ligt linksonder, zoals bij macOS.
public struct Eilandplek: Equatable, Sendable {
    public let uitsparing: Uitsparing
    /// Het midden van de uitsparing, aan de bovenrand van het scherm.
    public let bovenMidden: CGPoint

    /// - Parameters:
    ///   - scherm: het hele scherm.
    ///   - veiligeRandBoven: hoogte van de strook naast de uitsparing. 0 zonder uitsparing.
    ///   - links: het vrije vlak links van de uitsparing, als dat er is.
    ///   - rechts: het vrije vlak rechts van de uitsparing, als dat er is.
    public init(scherm: CGRect, veiligeRandBoven: CGFloat, links: CGRect?, rechts: CGRect?) {
        if let links, let rechts, veiligeRandBoven > 0, rechts.minX > links.maxX {
            uitsparing = Uitsparing(
                breedte: rechts.minX - links.maxX, hoogte: veiligeRandBoven, isNep: false)
            bovenMidden = CGPoint(x: (links.maxX + rechts.minX) / 2, y: scherm.maxY)
        } else {
            uitsparing = .nep
            bovenMidden = CGPoint(x: scherm.midX, y: scherm.maxY)
        }
    }

    /// Het vlak voor een venster van deze maat: tegen de bovenrand, om het midden.
    public func vlak(voor maat: CGSize) -> CGRect {
        CGRect(
            x: bovenMidden.x - maat.width / 2, y: bovenMidden.y - maat.height,
            width: maat.width, height: maat.height)
    }
}
