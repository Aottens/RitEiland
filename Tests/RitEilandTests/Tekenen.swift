import AppKit
import SwiftUI
import Testing

/// Tekent een venster zonder het te tonen, en bewaart het in `uitvoer/`.
@MainActor
func teken(_ inhoud: some View, maat: NSSize, als naam: String) throws {
    _ = NSApplication.shared
    let venster = NSWindow(
        contentRect: NSRect(origin: .zero, size: maat), styleMask: [.titled],
        backing: .buffered, defer: false)
    venster.isReleasedWhenClosed = false
    let vlak = NSHostingView(
        rootView: inhoud.background(Color(nsColor: .windowBackgroundColor)))
    venster.contentView = vlak
    vlak.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: .now.addingTimeInterval(0.2))
    let beeld = try #require(vlak.bitmapImageRepForCachingDisplay(in: vlak.bounds))
    vlak.cacheDisplay(in: vlak.bounds, to: beeld)
    // Meer dan één kleur: er staat echt iets.
    var kleuren: Set<String> = []
    for x in stride(from: 0, to: beeld.pixelsWide, by: 7) {
        for y in stride(from: 0, to: beeld.pixelsHigh, by: 7) {
            kleuren.insert("\(beeld.colorAt(x: x, y: y) as Any)")
        }
    }
    #expect(kleuren.count > 5)
    let map = URL(filePath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "uitvoer")
    try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    try #require(beeld.representation(using: .png, properties: [:]))
        .write(to: map.appending(path: "\(naam).png"))
}
