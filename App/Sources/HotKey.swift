import Carbon.HIToolbox

/// Raccourci global. Carbon est la seule API qui capte la touche sans demander l'Accessibilité.
// ponytail: un seul raccourci ; distinguer par EventHotKeyID quand ⌃⇧Espace arrivera (étape 3).
@MainActor
final class HotKey {
    private let action: @MainActor () -> Void
    private var hotKey: EventHotKeyRef?

    init(keyCode: Int, modifiers: Int, action: @escaping @MainActor () -> Void) {
        self.action = action
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, _, context in
            let hotKey = Unmanaged<HotKey>.fromOpaque(context!).takeUnretainedValue()
            MainActor.assumeIsolated { hotKey.action() }
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), nil)
        let status = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers),
                                         EventHotKeyID(signature: 0x474F_5554, id: 1), // « GOUT »
                                         GetEventDispatcherTarget(), 0, &hotKey)
        if status != noErr { NSLog("Goutte : raccourci refusé par macOS (%d)", status) }
    }
}
