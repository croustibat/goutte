import AppKit
import Carbon.HIToolbox
import Testing

@MainActor
struct ShortcutTests {
    private static let suite = "goutte-tests-raccourcis"
    private static func emptyDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func refuseCeQuiSertPartout() {
        func accepts(_ key: Int, _ flags: NSEvent.ModifierFlags) -> Bool { Shortcut(keyDown(UInt16(key), flags)) != nil }
        #expect(accepts(kVK_Space, .control) && accepts(kVK_Space, .option) && accepts(kVK_Space, [.command, .shift]))
        #expect(accepts(kVK_ANSI_G, [.command, .shift]) && accepts(kVK_ANSI_G, [.control, .option]) && accepts(kVK_F5, []))
        #expect(!accepts(kVK_Space, []) && !accepts(kVK_Space, .shift))
        #expect(!accepts(kVK_ANSI_C, []) && !accepts(kVK_ANSI_C, .command) && !accepts(kVK_ANSI_C, .control))
        #expect(!accepts(kVK_ANSI_C, .option) && !accepts(kVK_ANSI_C, [.option, .shift])) // « | » et « \ » en AZERTY
    }

    @Test func libelles() {
        #expect(ShortcutAction.bar.standard.label == "⌃ Espace")
        #expect(ShortcutAction.clipboard.standard.label == "⌃⇧ Espace")
        #expect(Shortcut(keyCode: kVK_F5, modifiers: 0).label == "F5")
        #expect(Shortcut(keyCode: kVK_LeftArrow, modifiers: controlKey | cmdKey).label == "⌃⌘←")
    }

    @Test func laCombinaisonTapeeVaALaLigneChoisieEtEstRetenue() {
        let defaults = Self.emptyDefaults()
        let model = ShortcutModel(defaults: defaults)
        var closed = false
        model.onClose = { closed = true }
        let typed = Shortcut(keyCode: kVK_Space, modifiers: optionKey)

        model.handleKey(keyDown(49, .option))
        #expect(model.shortcuts[.bar] == typed)
        model.handleKey(keyDown(125)) // ↓
        model.handleKey(keyDown(49, .option)) // déjà pris par l'autre ligne
        #expect(model.shortcuts[.clipboard] == ShortcutAction.clipboard.standard && model.message != nil)
        model.handleKey(keyDown(8, .command, "c"))
        #expect(model.shortcuts[.clipboard] == ShortcutAction.clipboard.standard)
        model.isAvailable = { _ in false }
        model.handleKey(keyDown(5, [.command, .shift], "g"))
        #expect(model.shortcuts[.clipboard] == ShortcutAction.clipboard.standard)
        #expect(ShortcutModel(defaults: defaults).shortcuts[.bar] == typed)

        model.isAvailable = { _ in true }
        model.handleKey(keyDown(126)) // ↑
        model.handleKey(keyDown(51)) // ⌫
        #expect(model.shortcuts[.bar] == ShortcutAction.bar.standard)
        #expect(!closed)
        model.handleKey(keyDown(13, .command, "w"))
        #expect(closed)
    }
}
