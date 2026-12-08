import AppKit
import Testing

@MainActor @discardableResult
func press(_ keyCode: UInt16, _ flags: NSEvent.ModifierFlags = [], on model: BarModel) -> Bool {
    model.handleKey(keyDown(keyCode, flags))
}

func keyDown(_ keyCode: UInt16, _ flags: NSEvent.ModifierFlags = [], _ characters: String = "") -> NSEvent {
    NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil,
        characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode
    )!
}

@MainActor
struct BarModelTests {
    private let model = BarModel(store: ClipStore(folder: .temporaryDirectory, pasteboard: .withUniqueName()))

    @discardableResult
    private func press(_ keyCode: UInt16, _ flags: NSEvent.ModifierFlags = []) -> Bool {
        GoutteTests.press(keyCode, flags, on: model)
    }

    @Test func tabParcourtLesRondsPuisRevientAuChamp() {
        let visited = (0..<3).map { _ in press(48); return model.focus }
        #expect(visited == [.apps, .clipboard, .root])
        press(48, .shift)
        #expect(model.focus == .clipboard)
    }

    @Test func flechesCommeTabSaufQuandDuTexteEstTape() {
        let visited = (0..<3).map { _ in press(124); return model.focus }
        #expect(visited == [.apps, .clipboard, .root])
        press(123)
        #expect(model.focus == .clipboard)
        model.query = "s"
        #expect(!press(124) && !press(123)) // au champ : le curseur bouge
        #expect(model.focus == .root)
    }

    @Test(arguments: [36, 76, 49] as [UInt16])
    func entreeOuEspaceOuvreLeRondVise(key: UInt16) {
        press(48)
        press(48)
        #expect(press(key))
        #expect(model.mode == .clipboard)
        #expect(model.focus == .root)
    }

    @Test func espaceSansRondViseVaAuChamp() { #expect(!press(49)) }

    @Test func taperRamèneAuChamp() {
        press(48)
        model.query = "s"
        #expect(model.focus == .root)
        #expect(press(48)) // consommé : le champ garde le clavier
        #expect(model.focus == .root)
    }
}
