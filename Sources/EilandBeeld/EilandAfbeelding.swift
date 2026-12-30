import CoreGraphics
import Foundation
import ImageIO
import RitEilandKern
import SwiftUI
import UniformTypeIdentifiers

/// Tekent het eiland als afbeelding, zonder venster.
@MainActor
public enum EilandAfbeelding {
    public enum Fout: Error {
        case tekenenMislukt
        case schrijvenMislukt
    }

    /// Het eiland tegen de bovenrand van een stuk nagebootst scherm.
    public static func teken(
        _ waardes: EilandWaardes, uitsparing: Uitsparing = .nep, isOpen: Bool = false,
        isPauze: Bool = false, schaal: CGFloat = 2
    ) throws -> CGImage {
        let scherm = EilandView(
            waardes: waardes, uitsparing: uitsparing, isOpen: isOpen, isPauze: isPauze)
            .padding(.horizontal, 60)
            .padding(.bottom, 60)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.36, green: 0.52, blue: 0.70),
                             Color(red: 0.62, green: 0.70, blue: 0.76)],
                    startPoint: .top, endPoint: .bottom))
        let tekenaar = ImageRenderer(content: scherm)
        tekenaar.scale = schaal
        guard let beeld = tekenaar.cgImage else { throw Fout.tekenenMislukt }
        return beeld
    }

    public static func bewaar(_ beeld: CGImage, als bestand: URL) throws {
        try FileManager.default.createDirectory(
            at: bestand.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard
            let doel = CGImageDestinationCreateWithURL(
                bestand as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw Fout.schrijvenMislukt }
        CGImageDestinationAddImage(doel, beeld, nil)
        guard CGImageDestinationFinalize(doel) else { throw Fout.schrijvenMislukt }
    }
}
