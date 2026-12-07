import Accessibility
import AppKit
import Observation

enum BarMode: CaseIterable {
    case root, apps, clipboard

    var symbol: String {
        switch self {
        case .root: "magnifyingglass"
        case .apps: "square.grid.2x2"
        case .clipboard: "list.clipboard"
        }
    }

    var title: String {
        switch self {
        case .root: "Rechercher une app"
        case .apps: "Applications"
        case .clipboard: "Presse-papier"
        }
    }
}

@MainActor @Observable
final class BarModel {
    private static let launchesKey = "launches"

    var mode = BarMode.root { didSet { focus = .root; refresh() } }
    var query = "" { didSet { focus = .root; refresh() } }
    /// Rond visé par Tab ; `.root` = le champ. Le champ garde le clavier : taper ramène à la recherche.
    private(set) var focus = BarMode.root
    private(set) var results: [AppItem] = []
    private(set) var selection = 0
    @ObservationIgnored private var apps: [AppItem] = []
    @ObservationIgnored var onClose: () -> Void = {}

    /// Barre seule, sans liste : c'est là que les boutons se détachent.
    var isIdle: Bool { mode == .root && query.isEmpty }

    func reset() {
        mode = .root
        query = ""
        Task {
            apps = await Task.detached(priority: .userInitiated) { AppCatalog.scan() }.value
            refresh()
        }
    }

    func launch(_ app: AppItem) {
        var launches = Self.launches
        launches[app.url.path, default: 0] += 1
        UserDefaults.standard.set(launches, forKey: Self.launchesKey)
        onClose()
        NSWorkspace.shared.openApplication(at: app.url, configuration: .init()) { _, error in
            guard let error else { return }
            Task { @MainActor in
                NSApp.activate()
                NSAlert(error: error).runModal()
            }
        }
    }

    /// Renvoie vrai si la touche est consommée ; sinon elle va au champ de texte.
    /// Codes physiques : ⌘1 et ⌘4 marchent ainsi en AZERTY sans Maj.
    func handleKey(_ event: NSEvent) -> Bool {
        let command = event.modifierFlags.contains(.command)
        switch (Int(event.keyCode), command) {
        case (53, _): // Échap
            if isIdle { onClose() } else { mode = .root; query = "" }
        case (125, false): // ↓
            selection = min(selection + 1, max(results.count - 1, 0))
        case (126, false): // ↑
            selection = max(selection - 1, 0)
        case (48, false): // Tab, Maj-Tab. Liste ouverte : sans effet, pour que le champ garde le clavier.
            if isIdle { moveFocus(by: event.modifierFlags.contains(.shift) ? -1 : 1) }
        case (49, false) where focus != .root: // Espace sur un rond
            mode = focus
        case (36, false), (76, false): // Entrée, Entrée du pavé numérique
            if focus != .root {
                mode = focus
            } else if results.indices.contains(selection) {
                launch(results[selection])
            }
        case (18, true): mode = .apps
        case (21, true): mode = .clipboard
        default:
            // Un ⌘Q réflexe ferme la barre, pas Goutte.
            guard command, event.charactersIgnoringModifiers == "q" else { return false }
            onClose()
        }
        return true
    }

    private func moveFocus(by step: Int) {
        let stops = BarMode.allCases
        focus = stops[(stops.firstIndex(of: focus)! + step + stops.count) % stops.count]
        // Le focus réel ne bouge pas : VoiceOver doit être prévenu.
        AccessibilityNotification.Announcement(focus.title).post()
    }

    private static var launches: [String: Int] {
        UserDefaults.standard.dictionary(forKey: launchesKey) as? [String: Int] ?? [:]
    }

    private func refresh() {
        results = isIdle || mode == .clipboard
            ? [] : AppCatalog.search(query, in: apps, launches: Self.launches)
        selection = 0
    }
}
