import Carbon.HIToolbox
import ServiceManagement
import SwiftUI

@main
struct GoutteApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("Goutte", systemImage: "drop") {
            Button("Ouvrir la barre (⌃ Espace)") { delegate.panel.open() }
            Button("Presse-papier (⌃⇧ Espace)") { delegate.panel.open(.clipboard) }
            Divider()
            Button("Quitter Goutte") { NSApp.terminate(nil) }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = ClipStore(folder: .applicationSupportDirectory.appending(path: "Goutte"), pasteboard: .general)
    private(set) lazy var panel = BarPanel(store: store)

    func applicationDidFinishLaunching(_ notification: Notification) {
        HotKey.register(keyCode: kVK_Space, modifiers: controlKey) { [panel] in panel.toggle(.root) }
        HotKey.register(keyCode: kVK_Space, modifiers: controlKey | shiftKey) { [panel] in panel.toggle(.clipboard) }
        Task { await store.start() }
        openAtLogin()
    }

    /// Une seule fois : si tu retires Goutte des éléments d'ouverture dans Réglages, elle n'y revient pas.
    private func openAtLogin() {
        let key = "openAtLoginAsked"
        guard Bundle.main.bundlePath.hasPrefix("/Applications/"), !UserDefaults.standard.bool(forKey: key) else { return }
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
