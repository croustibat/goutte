import Carbon.HIToolbox
import SwiftUI

@main
struct GoutteApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("Goutte", systemImage: "drop") {
            Button("Ouvrir la barre (⌥ Espace)") { delegate.panel.open() }
            Divider()
            Button("Quitter Goutte") { NSApp.terminate(nil) }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = ClipStore(folder: .applicationSupportDirectory.appending(path: "Goutte"), pasteboard: .general)
    private(set) lazy var panel = BarPanel(store: store)
    private var hotKey: HotKey?

    func applicationDidFinishLaunching(_ notification: Notification) {
        hotKey = HotKey(keyCode: kVK_Space, modifiers: optionKey) { [panel] in panel.toggle() }
        Task { await store.start() }
    }

    /// Relancer Goutte depuis le Finder ouvre la barre.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        panel.open()
        return false
    }
}
