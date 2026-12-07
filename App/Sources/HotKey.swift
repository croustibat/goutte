import Carbon.HIToolbox

/// Raccourcis globaux, gardés tant que l'app tourne. Carbon est la seule API qui capte la touche sans demander l'Accessibilité.
@MainActor
enum HotKey {
    private static var actions: [@MainActor () -> Void] = []

    static func register(keyCode: Int, modifiers: Int, action: @escaping @MainActor () -> Void) {
        if actions.isEmpty { installHandler() }
        var hotKey: EventHotKeyRef?
        let status = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers),
                                         EventHotKeyID(signature: 0x474F_5554, id: UInt32(actions.count)), // « GOUT »
                                         GetEventDispatcherTarget(), 0, &hotKey)
        if status != noErr { NSLog("Goutte : raccourci refusé par macOS (%d)", status) }
        actions.append(action)
    }

    private static func installHandler() {
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            var id = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard status == noErr else { return status }
            MainActor.assumeIsolated { HotKey.actions[Int(id.id)]() }
            return noErr
        }, 1, &pressed, nil, nil)
    }
}
