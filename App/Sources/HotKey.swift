import Carbon.HIToolbox

/// Raccourcis globaux. Carbon est la seule API qui capte la touche sans demander l'Accessibilité.
@MainActor
enum HotKey {
    private static var actions: [@MainActor () -> Void] = []
    private static var references: [EventHotKeyRef] = []
    private static var handlerInstalled = false

    /// Faux si une autre app s'est réservé la combinaison.
    @discardableResult
    static func register(_ shortcut: Shortcut, action: @escaping @MainActor () -> Void) -> Bool {
        installHandler()
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(UInt32(shortcut.keyCode), UInt32(shortcut.modifiers),
                                         EventHotKeyID(signature: 0x474F_5554, id: UInt32(actions.count)), // « GOUT »
                                         GetEventDispatcherTarget(), 0, &reference)
        guard status == noErr, let reference else {
            NSLog("Goutte : raccourci refusé par macOS (%d)", status)
            return false
        }
        actions.append(action)
        references.append(reference)
        return true
    }

    static func unregisterAll() {
        references.forEach { UnregisterEventHotKey($0) }
        references = []
        actions = []
    }

    private static func installHandler() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            var id = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard status == noErr else { return status }
            MainActor.assumeIsolated {
                // Un appui encore en file d'attente quand les raccourcis changent ne désigne plus rien.
                if HotKey.actions.indices.contains(Int(id.id)) { HotKey.actions[Int(id.id)]() }
            }
            return noErr
        }, 1, &pressed, nil, nil)
    }
}
