import AppKit
import Carbon.HIToolbox

struct Shortcut: Equatable {
    let keyCode: Int
    /// Masque Carbon : cmdKey, controlKey, optionKey, shiftKey.
    let modifiers: Int

    private static let symbols = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
    private static let functionKeys = [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
    ]
    private static let names = [
        kVK_Space: "Espace", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_Escape: "Échap",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
    ]

    init(keyCode: Int, modifiers: Int) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Nil si la combinaison sert à écrire ou dans toutes les apps (« é », ⌘C, ⌃C) : Goutte la leur volerait partout.
    init?(_ event: NSEvent) {
        let flags = event.modifierFlags
        let pressed = [(flags.contains(.control), controlKey), (flags.contains(.option), optionKey),
                       (flags.contains(.shift), shiftKey), (flags.contains(.command), cmdKey)].filter(\.0).map(\.1)
        self.init(keyCode: Int(event.keyCode), modifiers: pressed.reduce(0, |))
        if Self.functionKeys.contains(keyCode) { return }
        if keyCode == kVK_Space {
            guard modifiers & (cmdKey | controlKey | optionKey) != 0 else { return nil }
        } else {
            guard pressed.count >= 2, modifiers & (cmdKey | controlKey) != 0 else { return nil }
        }
    }

    var label: String {
        let key = Self.functionKeys.firstIndex(of: keyCode).map { "F\($0 + 1)" }
            ?? Self.names[keyCode] ?? Self.character(of: keyCode) ?? "touche \(keyCode)"
        let symbols = Self.symbols.filter { modifiers & $0.0 != 0 }.map(\.1).joined()
        return symbols + (key.count > 1 && !symbols.isEmpty ? " " : "") + key
    }

    /// macOS garde la touche pour lui (Spotlight, méthodes de saisie…) et Goutte ne la reçoit jamais.
    var isTakenBySystem: Bool {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr, let keys = list?.takeRetainedValue() as? [[String: Any]] else { return false }
        return keys.contains {
            $0[kHISymbolicHotKeyEnabled] as? Bool == true && $0[kHISymbolicHotKeyCode] as? Int == keyCode
                && $0[kHISymbolicHotKeyModifiers] as? Int == modifiers
        }
    }

    /// Lettre de la touche sur le clavier actif : la même touche est A en AZERTY et Q en QWERTY.
    private static func character(of keyCode: Int) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        return data.withUnsafeBytes { bytes in
            guard let layout = bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            var (dead, length, characters) = (UInt32(0), 0, [UniChar](repeating: 0, count: 4))
            let status = UCKeyTranslate(layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                        OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, characters.count, &length, &characters)
            let text = String(utf16CodeUnits: characters, count: length).uppercased()
            return status == noErr && !text.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)).isEmpty ? text : nil
        }
    }
}

enum ShortcutAction: String, CaseIterable {
    case bar, clipboard

    var title: String {
        switch self {
        case .bar: "Ouvrir la barre"
        case .clipboard: "Ouvrir le presse-papier"
        }
    }

    var mode: BarMode { self == .bar ? .root : .clipboard }

    var standard: Shortcut {
        Shortcut(keyCode: kVK_Space, modifiers: self == .bar ? controlKey : controlKey | shiftKey)
    }
}
