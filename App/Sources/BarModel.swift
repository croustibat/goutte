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

enum BarResult: Identifiable {
    case calculation(Calculation)
    case password(Password)
    case app(AppItem)

    var id: String {
        switch self {
        case .calculation: "calcul"
        case .password: "mot de passe"
        case .app(let app): app.url.path
        }
    }

    var title: String {
        switch self {
        case .calculation(let calculation): calculation.text(grouped: true)
        case .password(let password): password.text
        case .app(let app): app.name
        }
    }
}

@MainActor @Observable
final class BarModel {
    private static let launchesKey = "launches"
    private static let passwordLengthKey = "passwordLength"
    private static let passwordSymbolsKey = "passwordSymbols"

    var mode = BarMode.root { didSet { focus = .root; refresh() } }
    var query = "" { didSet { focus = .root; refresh() } }
    /// Rond visé par Tab ou les flèches ; `.root` = le champ. Le champ garde le clavier : taper ramène à la recherche.
    private(set) var focus = BarMode.root
    private(set) var results: [BarResult] = []
    private(set) var clips: [ClipItem] = []
    /// macOS n'autorise pas (encore) Goutte à lire le presse-papier.
    private(set) var clipsBlocked = false
    private(set) var selection = 0
    @ObservationIgnored let store: ClipStore
    @ObservationIgnored private var apps: [AppItem] = []
    @ObservationIgnored private var password: Password?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored var onClose: () -> Void = {}
    @ObservationIgnored var onPaste: () -> Void = {}
    @ObservationIgnored var onSettings: () -> Void = {}
    @ObservationIgnored var onScroll: (_ down: Bool) -> Void = { _ in }

    init(store: ClipStore, defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults
        store.onChange = { [weak self] in
            if let self, mode == .clipboard { reload() }
        }
    }

    /// Barre seule, sans liste : c'est là que les boutons se détachent.
    var isIdle: Bool { mode == .root && query.isEmpty }

    @discardableResult
    func reset(to mode: BarMode = .root) -> Task<Void, Never> {
        self.mode = mode
        query = ""
        return Task {
            apps = await Task.detached(priority: .userInitiated) { AppCatalog.scan() }.value
            reload()
        }
    }

    func open(_ result: BarResult) {
        switch result {
        case .calculation(let calculation): paste { try store.copy(calculation.text(grouped: false)) }
        case .password(let password): paste { store.copySecret(password.text) }
        case .app(let app): launch(app)
        }
    }

    private func launch(_ app: AppItem) {
        var launches = launches
        launches[app.url.path, default: 0] += 1
        defaults.set(launches, forKey: Self.launchesKey)
        onClose()
        NSWorkspace.shared.openApplication(at: app.url, configuration: .init()) { _, error in
            guard let error else { return }
            Task { @MainActor in
                NSApp.activate()
                NSAlert(error: error).runModal()
            }
        }
    }

    func select(_ index: Int) { selection = index }

    func pasteSelection() {
        guard clips.indices.contains(selection) else { return }
        paste { try store.copy(clips[selection]) }
    }

    private func paste(_ copy: () throws -> Void) {
        do {
            try copy()
            onPaste()
        } catch {
            NSLog("Goutte : copie illisible (%@)", error.localizedDescription)
            NSSound.beep()
        }
    }

    func openPasteboardSettings() {
        onClose()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Pasteboard")!)
    }

    /// Renvoie vrai si la touche est consommée ; sinon elle va au champ de texte.
    /// Codes physiques : ⌘1 et ⌘4 marchent ainsi en AZERTY sans Maj.
    func handleKey(_ event: NSEvent) -> Bool {
        let command = event.modifierFlags.contains(.command)
        switch (Int(event.keyCode), command) {
        case (53, _): // Échap
            if isIdle { onClose() } else { mode = .root; query = "" }
        case (125, false): // ↓
            selection = min(selection + 1, lastRow)
        case (126, false): // ↑
            selection = max(selection - 1, 0)
        case (48, false): // Tab, Maj-Tab. Liste ouverte : sans effet, pour que le champ garde le clavier.
            if isIdle {
                moveFocus(by: event.modifierFlags.contains(.shift) ? -1 : 1)
            } else if passwordSelected {
                togglePasswordSymbols()
            }
        case (124, false) where isIdle: moveFocus(by: 1) // → ; texte tapé : déplace le curseur
        case (123, false) where isIdle: moveFocus(by: -1) // ←
        case (124, false) where passwordSelected: resizePassword(by: 1)
        case (123, false) where passwordSelected: resizePassword(by: -1)
        case (49, false) where focus != .root: // Espace sur un rond
            mode = focus
        case (36, false), (76, false): // Entrée, Entrée du pavé numérique
            if focus != .root {
                mode = focus
            } else if mode == .clipboard {
                if clipsBlocked { openPasteboardSettings() } else { pasteSelection() }
            } else if results.indices.contains(selection) {
                open(results[selection])
            }
        case (116, false) where mode == .clipboard: onScroll(false) // Page précédente (fn ↑)
        case (121, false) where mode == .clipboard: onScroll(true) // Page suivante (fn ↓)
        case (51, true) where mode == .clipboard: // ⌘⌫
            if clips.indices.contains(selection) { store.delete(clips[selection]) }
        case (18, true): mode = .apps
        case (21, true): mode = .clipboard
        default:
            guard command else { return false }
            switch event.charactersIgnoringModifiers {
            case "q": onClose() // un ⌘Q réflexe ferme la barre, pas Goutte
            case ",": onClose(); onSettings()
            default: return false
            }
        }
        return true
    }

    func resizePassword(by step: Int) {
        guard let password else { return }
        defaults.set(password.options.length + step, forKey: Self.passwordLengthKey)
        // Une longueur tapée (« mdp 32 ») l'emporterait sur la flèche : on garde le mot seul, mdp ou pw.
        query = String(query.prefix { !$0.isNumber }).trimmingCharacters(in: .whitespaces)
    }

    func togglePasswordSymbols() {
        defaults.set(!savedPasswordOptions.symbols, forKey: Self.passwordSymbolsKey)
        refresh()
    }

    private var passwordSelected: Bool { password != nil && selection == 0 }

    private var savedPasswordOptions: Password.Options {
        var options = Password.Options()
        if let length = defaults.object(forKey: Self.passwordLengthKey) as? Int { options.length = length }
        if let symbols = defaults.object(forKey: Self.passwordSymbolsKey) as? Bool { options.symbols = symbols }
        return options
    }

    private func moveFocus(by step: Int) {
        let stops = BarMode.allCases
        focus = stops[(stops.firstIndex(of: focus)! + step + stops.count) % stops.count]
        // Le focus réel ne bouge pas : VoiceOver doit être prévenu.
        AccessibilityNotification.Announcement(focus.title).post()
    }

    private var launches: [String: Int] {
        defaults.dictionary(forKey: Self.launchesKey) as? [String: Int] ?? [:]
    }

    private var lastRow: Int { max((mode == .clipboard ? clips.count : results.count) - 1, 0) }

    /// Données arrivées en arrière-plan : la ligne visée ne doit pas sauter sous les doigts.
    private func reload() {
        let kept = selection
        refresh()
        selection = min(kept, lastRow)
    }

    private func refresh() {
        let options = mode == .root ? Password.options(in: query, saved: savedPasswordOptions) : nil
        // Mêmes options : le mot de passe affiché ne change pas sous les yeux.
        if options != password?.options {
            password = options.map(Password.init)
            if let options {
                let symbols = options.symbols ? "avec" : "sans"
                AccessibilityNotification.Announcement(
                    "Mot de passe de \(options.length) caractères, \(symbols) caractères spéciaux").post()
            }
        }
        if mode == .root, let calculation = Calculation(query) {
            results = [.calculation(calculation)]
            // Le champ garde le clavier : VoiceOver ne lirait pas le résultat tout seul.
            AccessibilityNotification.Announcement(results[0].title).post()
        } else {
            let found = isIdle || mode == .clipboard
                ? [] : AppCatalog.search(query, in: apps, launches: launches)
            results = (password.map { [.password($0)] } ?? []) + found.map(BarResult.app)
        }
        clipsBlocked = !store.canRead
        clips = mode == .clipboard && !clipsBlocked ? store.search(query) : []
        selection = 0
    }
}
