import AppKit
import Testing

@MainActor
struct PasswordTests {
    @Test(arguments: [("mdp", 20), (" MDP ", 20), ("mdp 32", 32), ("mdp12", 12), ("mdp 3", 8), ("mdp 999", 64)])
    func comprendLaDemande(typed: String, length: Int) { #expect(Password.length(in: typed) == length) }

    @Test(arguments: ["", "md", "mdpa", "mdp a", "mdp 1000", "amdp", "mots de passe"])
    func ignoreLeReste(typed: String) { #expect(Password.length(in: typed) == nil) }

    @Test(arguments: [8, 20, 64])
    func melangeToutesLesSortes(length: Int) {
        let passwords = (0..<200).map { _ in Password.generate(length: length) }
        #expect(Set(passwords).count == 200)
        for password in passwords {
            #expect(password.count == length)
            #expect(Password.classes.allSatisfy { !Set($0).isDisjoint(with: password) })
            #expect(Set(password).isDisjoint(with: "IOl01"))
        }
    }

    @Test func entreeColleSansGarderDansLHistorique() async {
        let pasteboard = NSPasteboard.withUniqueName()
        let store = ClipStore(folder: .temporaryDirectory.appending(path: UUID().uuidString), pasteboard: pasteboard)
        let model = BarModel(store: store)
        var pasted = false
        model.onPaste = { pasted = true }
        model.query = "mdp"
        let shown = model.results.first?.title
        model.query = "mdp " // même demande : même mot de passe
        #expect(shown?.count == 20 && model.results.first?.title == shown)
        press(36, on: model)
        #expect(pasted)
        #expect(pasteboard.string(forType: .string) == shown)
        await store.poll()?.value
        #expect(store.items.isEmpty)
        // Un autre Goutte, ou un autre gestionnaire, doit l'ignorer aussi.
        #expect(pasteboard.types?.contains(.init("org.nspasteboard.ConcealedType")) == true)

        await model.reset().value
        model.query = "mdp"
        #expect(model.results.first?.title != shown)
    }
}
