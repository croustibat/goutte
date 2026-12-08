import ServiceManagement
import SwiftUI

@main
struct GoutteApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("Goutte", systemImage: "drop") {
            ForEach(ShortcutAction.allCases, id: \.self) { action in
                Button("\(action.title) (\(delegate.shortcuts.label(action)))") { delegate.panel.open(action.mode) }
            }
            Divider()
            Button("Raccourcis…") { delegate.shortcutWindow.open() }
            Button("Quitter Goutte") { NSApp.terminate(nil) }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = ClipStore(folder: .applicationSupportDirectory.appending(path: "Goutte"), pasteboard: .general)
    let shortcuts = ShortcutModel()
    private(set) lazy var panel = BarPanel(store: store) { [weak self] in self?.shortcutWindow.open() }
    private(set) lazy var shortcutWindow = ShortcutWindow(model: shortcuts) { [weak self] in self?.registerShortcuts() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerShortcuts()
        Task { await store.start() }
        openAtLogin()
    }

    private func registerShortcuts() {
        HotKey.unregisterAll()
        for action in ShortcutAction.allCases {
            HotKey.register(shortcuts.shortcuts[action]!) { [panel] in panel.toggle(action.mode) }
        }
    }

    /// Une seule fois : si on retire Goutte des éléments d'ouverture dans Réglages, elle n'y revient pas.
    private func openAtLogin() {
        let key = "openAtLoginAsked"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        shortcutWindow.open() // premier lancement : sans fenêtre, rien ne dirait comment ouvrir la barre
        guard Bundle.main.bundlePath.hasPrefix("/Applications/") else { return }
        do {
            try SMAppService.mainApp.register()
            UserDefaults.standard.set(true, forKey: key)
        } catch {
            NSLog("Goutte : lancement au démarrage refusé (%@)", error.localizedDescription)
        }
    }

    /// Relancer Goutte depuis le Finder ouvre la barre.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        panel.open()
        return false
    }
}
