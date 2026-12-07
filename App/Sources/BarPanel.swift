import AppKit
import SwiftUI

/// Fenêtre flottante qui prend le clavier sans activer Goutte : l'app en cours garde sa place.
final class BarPanel: NSPanel {
    private let model = BarModel()

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 760, height: 560),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        model.onClose = { [weak self] in self?.orderOut(nil) }
    }

    override var canBecomeKey: Bool { true }

    func toggle() {
        if isVisible { orderOut(nil) } else { open() }
    }

    func open() {
        model.reset()
        // Vue neuve à chaque ouverture : focus et animation repartent de zéro.
        contentView = NSHostingView(rootView: BarView(model: model))
        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? .main {
            let area = screen.visibleFrame
            setFrameOrigin(NSPoint(x: area.midX - frame.width / 2,
                                   y: area.maxY - area.height * 0.18 - frame.height))
        }
        makeKeyAndOrderFront(nil)
        // @FocusState est ignoré dans ce panneau : on donne le clavier au champ par AppKit.
        contentView?.layoutSubtreeIfNeeded()
        makeFirstResponder(contentView?.firstTextField)
    }

    override func resignKey() {
        super.resignKey()
        orderOut(nil)
    }

    override func sendEvent(_ event: NSEvent) {
        // Une touche morte en cours (^ puis e) appartient au champ de texte.
        let composing = (firstResponder as? NSTextView)?.hasMarkedText() ?? false
        if event.type == .keyDown, !composing, model.handleKey(event) { return }
        super.sendEvent(event)
    }
}

private extension NSView {
    var firstTextField: NSTextField? {
        self as? NSTextField ?? subviews.lazy.compactMap(\.firstTextField).first
    }
}
