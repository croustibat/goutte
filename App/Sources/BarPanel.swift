import AppKit
import SwiftUI

/// Fenêtre flottante qui prend le clavier sans activer Goutte : l'app en cours garde sa place.
final class BarPanel: NSPanel {
    private let model: BarModel

    init(store: ClipStore, onSettings: @escaping () -> Void) {
        model = BarModel(store: store)
        model.onSettings = onSettings
        super.init(contentRect: NSRect(x: 0, y: 0, width: 960, height: 620),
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
        model.onPaste = { [weak self] in self?.paste() }
        model.onScroll = { [weak self] down in
            let preview = self?.contentView?.firstDescendant { view in
                (view as? NSScrollView).flatMap { $0.documentView is NSTextView ? $0 : nil }
            }
            if down { preview?.pageDown(nil) } else { preview?.pageUp(nil) }
        }
    }

    /// Sans l'autorisation Accessibilité, la copie attend quand même dans le presse-papier.
    private func paste() {
        orderOut(nil)
        // Pas CGPreflightPostEventAccess : sa réponse reste figée jusqu'au redémarrage de l'app.
        guard AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) else { return }
        Task {
            // Le temps que l'app d'avant récupère le clavier.
            try? await Task.sleep(for: .milliseconds(100))
            for down in [true, false] {
                let key = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: down) // V
                key?.flags = .maskCommand
                key?.post(tap: .cgSessionEventTap)
            }
        }
    }

    override var canBecomeKey: Bool { true }

    /// Le même raccourci ferme ; ⌃⇧Espace, barre ouverte, passe au presse-papier.
    func toggle(_ mode: BarMode) {
        if !isVisible { open(mode) } else if mode == .root || mode == model.mode { orderOut(nil) } else { model.mode = mode }
    }

    func open(_ mode: BarMode = .root) {
        model.reset(to: mode)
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
        makeFirstResponder(contentView?.firstDescendant { $0 as? NSTextField })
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
    func firstDescendant<T>(_ match: (NSView) -> T?) -> T? {
        if let found = match(self) { return found }
        for view in subviews {
            if let found = view.firstDescendant(match) { return found }
        }
        return nil
    }
}
