import SwiftUI

/// Comme la barre, prend le clavier sans activer Goutte : macOS refuse souvent de mettre au premier plan une app sans icône dans le Dock.
final class ShortcutWindow: NSPanel {
    private let model: ShortcutModel
    /// Remet les raccourcis en service.
    private let onDone: () -> Void

    init(model: ShortcutModel, onDone: @escaping () -> Void) {
        self.model = model
        self.onDone = onDone
        super.init(contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
        title = "Raccourcis de Goutte"
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        level = .floating
        contentView = NSHostingView(rootView: ShortcutView(model: model))
        model.onClose = { [weak self] in self?.close() }
        model.isAvailable = { shortcut in
            defer { HotKey.unregisterAll() }
            return HotKey.register(shortcut) {}
        }
    }

    func open() {
        model.refresh()
        if !isVisible { center() }
        makeKeyAndOrderFront(nil)
    }

    override func becomeKey() {
        super.becomeKey()
        HotKey.unregisterAll() // sinon la combinaison actuelle ouvrirait la barre au lieu d'arriver ici
        model.refresh()
    }

    override func resignKey() {
        super.resignKey()
        onDone()
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown { model.handleKey(event) } else { super.sendEvent(event) }
    }
}

private struct ShortcutView: View {
    let model: ShortcutModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Choisissez une ligne, puis tapez la combinaison voulue.")
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            ForEach(Array(ShortcutAction.allCases.enumerated()), id: \.element) { index, action in
                row(action, selected: index == model.selection) { model.select(index) }
                if model.taken.contains(action) {
                    note("macOS utilise déjà \(model.label(action)). Choisissez-en un autre, ou libérez-le dans Réglages Système > Clavier > Raccourcis clavier.")
                }
            }
            if let message = model.message { note(message) }
            Text("↑ ↓ choisir   ⌫ rétablir   Échap fermer")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 10)
        }
        .padding(16)
        .frame(width: 440)
        .fixedSize()
    }

    private func row(_ action: ShortcutAction, selected: Bool, choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            HStack {
                Text(action.title)
                Spacer()
                Text(model.label(action))
                    .fontWeight(.medium)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(selected ? .white.opacity(0.2) : .primary.opacity(0.08), in: .rect(cornerRadius: 7))
            }
            .font(.system(size: 15))
            .padding(.horizontal, 12)
            .frame(height: 44)
            .foregroundStyle(selected ? .white : .primary)
            .background(selected ? Color.accentColor : .clear, in: .rect(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func note(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.system(size: 12))
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
    }
}
