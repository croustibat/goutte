import ServiceManagement
import Sparkle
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
            if let updater = delegate.updater {
                Button("Rechercher les mises à jour…") { updater.checkForUpdates(nil) }
            }
            Button("Quitter Goutte") { NSApp.terminate(nil) }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, SPUStandardUserDriverDelegate {
    private let store = ClipStore(folder: .applicationSupportDirectory.appending(path: "Goutte"), pasteboard: .general)
    let shortcuts = ShortcutModel()
    private(set) lazy var panel = BarPanel(store: store) { [weak self] in self?.shortcutWindow.open() }
    /// Regarde une fois par jour sur GitHub. Sans clé publique (posée par script/release.sh), Sparkle refuserait de démarrer.
    private(set) lazy var updater = (Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String)?.isEmpty == false
        ? SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self) : nil
    private(set) lazy var shortcutWindow = ShortcutWindow(model: shortcuts) { [weak self] in self?.registerShortcuts() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerShortcuts()
        _ = updater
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

    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    /// Sans icône dans le Dock, la fenêtre de mise à jour s'ouvrirait derrière les autres.
    nonisolated func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        MainActor.assumeIsolated { NSApp.activate(ignoringOtherApps: true) }
    }

    /// Relancer Goutte depuis le Finder ouvre la barre.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        panel.open()
        return false
    }
}
