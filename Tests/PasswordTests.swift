import AppKit
import Testing

@MainActor
struct PasswordTests {
    /// Jamais écrits, donc sans fichier ; le test qui écrit prend un nom fixe pour ne pas en semer un par passage.
    private let defaults = UserDefaults(suiteName: "goutte-tests-\(UUID().uuidString)")!
    private let pasteboard = NSPasteboard.withUniqueName()
    private let store: ClipStore

    init() {
        store = ClipStore(folder: .temporaryDirectory.appending(path: UUID().uuidString), pasteboard: pasteboard)
    }

    private func shown(_ model: BarModel) -> Password? {
        if case .password(let password)? = model.results.first { password } else { nil }
    }

    @Test(arguments: [("mdp", 24), (" MDP ", 24), ("mdp 32", 32), ("mdp12", 12), ("mdp 3", 8), ("mdp 999", 64), ("pw", 24), ("PW 16", 16)])
    func comprendLaDemande(typed: String, length: Int) {
        let saved = Password.Options(length: 24, symbols: false)
        #expect(Password.options(in: typed, saved: saved) == .init(length: length, symbols: false))
    }

    @Test(arguments: ["", "md", "mdpa", "mdp a", "mdp 1000", "amdp", "mots de passe", "pwd", "pass"])
    func ignoreLeReste(typed: String) { #expect(Password.options(in: typed, saved: .init()) == nil) }

    @Test(arguments: [8, 20, 64], [true, false])
    func melangeToutesLesSortes(length: Int, symbols: Bool) {
        let passwords = (0..<200).map { _ in Password(.init(length: length, symbols: symbols)).text }
        #expect(Set(passwords).count == 200)
        for password in passwords {
            #expect(password.count == length)
            #expect(Password.lettersAndDigits.allSatisfy { !Set($0).isDisjoint(with: password) })
            #expect(Set(Password.symbols).isDisjoint(with: password) == !symbols)
            #expect(Set(password).isDisjoint(with: "IOl01"))
        }
    }

    @Test func flechesEtTabReglentEtSontRetenus() {
        let defaults = UserDefaults(suiteName: "goutte-tests")!
        defaults.removePersistentDomain(forName: "goutte-tests")
        let model = BarModel(store: store, defaults: defaults)
        model.query = "mdp"
        #expect(shown(model)?.options == .init(length: 20, symbols: true))
        press(124, on: model)
        press(124, on: model)
        press(123, on: model)
        press(48, on: model)
        #expect(shown(model)?.options == .init(length: 21, symbols: false))

        let next = BarModel(store: store, defaults: defaults)
        next.query = "mdp 64"
        #expect(shown(next)?.options == .init(length: 64, symbols: false))
        press(48, on: next) // la longueur tapée reste ponctuelle
        #expect(shown(next)?.options == .init(length: 64, symbols: true))
        next.query = "mdp"
        #expect(shown(next)?.options.length == 21)
        next.query = "mdp 64"
        press(124, on: next) // déjà au maximum
        #expect(shown(next)?.options.length == 64)
        press(123, on: next)
        #expect(shown(next)?.options.length == 63 && next.query == "mdp")
        next.query = "pw 40"
        press(123, on: next)
        #expect(shown(next)?.options.length == 39 && next.query == "pw")
    }

    @Test func entreeColleSansGarderDansLHistorique() async {
        let model = BarModel(store: store, defaults: defaults)
        var pasted = false
        model.onPaste = { pasted = true }
        model.query = "mdp"
        let first = shown(model)?.text
        model.query = "mdp " // même demande : même mot de passe
        #expect(first?.count == 20 && shown(model)?.text == first)
        press(36, on: model)
        #expect(pasted)
        #expect(pasteboard.string(forType: .string) == first)
        await store.poll()?.value
        #expect(store.items.isEmpty)
        // Un autre Goutte, ou un autre gestionnaire, doit l'ignorer aussi.
        #expect(pasteboard.types?.contains(.init("org.nspasteboard.ConcealedType")) == true)

        await model.reset().value
        model.query = "mdp"
        #expect(shown(model)?.text != first)
    }
}
