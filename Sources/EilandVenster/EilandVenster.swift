import AppKit
import EilandBeeld
import SwiftUI

/// Het zwevende venster met het eiland, tegen de bovenrand van het scherm.
///
/// Het pakt nooit de focus af, ook niet bij een klik op een knop.
@MainActor
public final class EilandVenster {
    let paneel: NSPanel
    private let stand: Eilandstand
    private var plek = Eilandplek(scherm: .zero, veiligeRandBoven: 0, links: nil, rechts: nil)
    private var dichtklappen: Task<Void, Never>?
    private var schermwissel: NSObjectProtocol?

    /// Zo lang blijft het eiland open nadat de muis weg is.
    static let wachttijd = Duration.milliseconds(300)

    public init(stand: Eilandstand, acties: EilandActies) {
        self.stand = stand
        paneel = Paneel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        // Boven de menubalk, op elk bureaublad en boven schermvullende apps.
        paneel.level = .statusBar
        paneel.collectionBehavior = [
            .canJoinAllSpaces, .canJoinAllApplications, .stationary, .ignoresCycle,
        ]
        paneel.hidesOnDeactivate = false
        // Blijft staan bij "Verberg RitEiland" en "Verberg andere".
        paneel.canHide = false
        paneel.isOpaque = false
        paneel.backgroundColor = .clear
        paneel.hasShadow = false
        paneel.isMovable = false
        paneel.animationBehavior = .none
        paneel.isReleasedWhenClosed = false

        let inhoud = Inhoud(rootView: EilandInhoud(stand: stand, acties: acties))
        inhoud.bijMuis = { [weak self] isErop in self?.muis(isErop: isErop) }
        paneel.contentView = inhoud
    }

    public var isZichtbaar: Bool { paneel.isVisible }

    public func toon() {
        zoekPlek()
        if schermwissel == nil {
            schermwissel = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.zoekPlek() }
            }
        }
        paneel.orderFrontRegardless()
    }

    public func verberg() {
        dichtklappen?.cancel()
        paneel.orderOut(nil)
        zetOpen(false)
        if let schermwissel { NotificationCenter.default.removeObserver(schermwissel) }
        schermwissel = nil
    }

    // MARK: Plek

    /// Kiest een scherm met een echte uitsparing, en anders het hoofdscherm.
    private func zoekPlek() {
        let schermen = NSScreen.screens
        guard let scherm = schermen.first(where: { $0.safeAreaInsets.top > 0 }) ?? schermen.first
        else { return }
        plek = Eilandplek(
            scherm: scherm.frame, veiligeRandBoven: scherm.safeAreaInsets.top,
            links: scherm.auxiliaryTopLeftArea, rechts: scherm.auxiliaryTopRightArea)
        stand.uitsparing = plek.uitsparing
        zetMaat()
    }

    private func zetMaat() {
        let maat = EilandView.maat(uitsparing: plek.uitsparing, isOpen: stand.isOpen)
        paneel.setFrame(plek.vlak(voor: maat), display: true)
    }

    // MARK: Openklappen

    func muis(isErop: Bool) {
        // Een laat muisbericht mag een verborgen eiland niet openklappen.
        guard isZichtbaar else { return }
        dichtklappen?.cancel()
        if isErop {
            zetOpen(true)
        } else {
            dichtklappen = Task { [weak self] in
                try? await Task.sleep(for: Self.wachttijd)
                guard !Task.isCancelled else { return }
                self?.zetOpen(false)
            }
        }
    }

    private func zetOpen(_ open: Bool) {
        guard stand.isOpen != open else { return }
        stand.isOpen = open
        zetMaat()
    }
}

private final class Paneel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// macOS schuift vensters anders onder de menubalk of de uitsparing.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

private struct EilandInhoud: View {
    let stand: Eilandstand
    let acties: EilandActies

    var body: some View {
        EilandView(
            waardes: stand.waardes, uitsparing: stand.uitsparing,
            isOpen: stand.isOpen, isPauze: stand.isPauze, acties: acties)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private final class Inhoud: NSHostingView<EilandInhoud> {
    var bijMuis: ((Bool) -> Void)?

    required init(rootView: EilandInhoud) {
        super.init(rootView: rootView)
        // Het venster bepaalt de maat, en het eiland mag juist wel in de
        // strook van de uitsparing staan.
        sizingOptions = []
        safeAreaRegions = []
        // Ook als een andere app actief is.
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                owner: self))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("wordt niet gebruikt") }

    /// De eerste klik werkt meteen, zonder eerst de app te activeren.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseEntered(with event: NSEvent) { bijMuis?(true) }
    override func mouseExited(with event: NSEvent) { bijMuis?(false) }
}
