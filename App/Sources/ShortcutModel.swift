import Accessibility
import AppKit
import Observation

@MainActor @Observable
final class ShortcutModel {
    private(set) var shortcuts: [ShortcutAction: Shortcut]
    private(set) var selection = 0
    private(set) var message: String?
    /// Combinaisons que macOS garde pour lui ; relues à chaque affichage, car on les libère dans Réglages Système.
    private(set) var taken: Set<ShortcutAction> = []
    @ObservationIgnored var onClose: () -> Void = {}
    /// Essaie la combinaison auprès de macOS.
    @ObservationIgnored var isAvailable: (Shortcut) -> Bool = { _ in true }
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        shortcuts = Dictionary(uniqueKeysWithValues: ShortcutAction.allCases.map { action in
            let saved = defaults.array(forKey: Self.key(action)) as? [Int]
            return (action, saved?.count == 2 ? Shortcut(keyCode: saved![0], modifiers: saved![1]) : action.standard)
        })
    }

    func label(_ action: ShortcutAction) -> String { shortcuts[action]!.label }

    func refresh() {
        message = nil
        taken = Set(ShortcutAction.allCases.filter { shortcuts[$0]!.isTakenBySystem })
    }

    func select(_ index: Int) {
        selection = index
        let action = ShortcutAction.allCases[index]
        AccessibilityNotification.Announcement("\(action.title), \(label(action))").post()
    }

    /// Pas de mode « enregistrement » : la combinaison tapée va à la ligne choisie. Toute touche est consommée.
    func handleKey(_ event: NSEvent) {
        let count = ShortcutAction.allCases.count
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        switch (event.keyCode, flags) {
        case (53, []), (36, []), (76, []): onClose() // Échap, Entrée
        case (125, []), (48, []): select((selection + 1) % count) // ↓, Tab
        case (126, []), (48, .shift): select((selection + count - 1) % count) // ↑, Maj-Tab
        case (51, []): assign(ShortcutAction.allCases[selection].standard) // ⌫
        case (_, .command) where ["w", "q"].contains(event.charactersIgnoringModifiers): onClose()
        default:
            if let shortcut = Shortcut(event) {
                assign(shortcut)
            } else {
                say("Il faut deux touches parmi ⌃ ⌥ ⇧ ⌘, dont ⌃ ou ⌘. Avec Espace, une seule suffit.")
            }
        }
    }

    private func assign(_ shortcut: Shortcut) {
        let action = ShortcutAction.allCases[selection]
        if let other = shortcuts.first(where: { $0.key != action && $0.value == shortcut })?.key {
            return say("\(shortcut.label) sert déjà à « \(other.title) ».")
        }
        guard isAvailable(shortcut) else { return say("\(shortcut.label) est réservé par une autre app.") }
        shortcuts[action] = shortcut
        defaults.set([shortcut.keyCode, shortcut.modifiers], forKey: Self.key(action))
        refresh()
        select(selection)
    }

    private func say(_ text: String) {
        message = text
        AccessibilityNotification.Announcement(text).post()
    }

    private static func key(_ action: ShortcutAction) -> String { "shortcut.\(action.rawValue)" }
}
