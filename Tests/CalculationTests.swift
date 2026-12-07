import AppKit
import Testing

struct CalculationTests {
    private let french = Locale(identifier: "fr_FR")

    @Test(arguments: [
        ("12*8", "96"), ("2+3*4", "14"), ("(2+3)*4", "20"), ("10-4-3", "3"), ("100/8/2", "6,25"),
        ("0,1+0.2", "0,3"), ("12 x 8", "96"), ("6×7", "42"), ("9÷2", "4,5"), ("1 234,5 + 1", "1235,5"),
        ("5*-2", "-10"), ("-2^2", "-4"), ("2^3^2", "512"), ("2^10", "1024"), ("9^0,5", "3"), ("2^-1", "0,5"),
        ("100+20%", "120"), ("100-20%", "80"), ("50*10%", "5"), ("100+20%*2", "100,4"),
        ("10/3*3", "10"), ("10/3*3-10", "0"), ("10/3", "3,3333333333"), ("1/3000", "0,0003333333333"),
        ("123456789*987654321", "121932631112635269"),
        // Frappe en cours
        ("12*8+", "96"), ("12*8=", "96"), ("5*(3+", "15"), ("2*(3+4", "14"),
    ])
    func calcule(typed: String, expected: String) {
        #expect(Calculation(typed)?.text(grouped: false, locale: french) == expected)
    }

    @Test(arguments: [
        "", "12", "-5", "12*", "x", "xcode", "1password", "c++", "7-zip", "1/0", "5/(2-2)", "0^-1", "(0-4)^0,5",
        "1.2.3+1", "2+)", "2**3", ".+1", "9^9^9", "10^200*10^200", String(repeating: "(", count: 100_000) + "1+1",
    ])
    func ignoreCeQuiNEstPasUnCalcul(typed: String) { #expect(Calculation(typed) == nil) }

    @Test func separeLesMilliersALEcranSeulement() {
        let result = Calculation("1234*1000,5")
        #expect(result?.text(grouped: true, locale: french) == "1\u{202F}234\u{202F}617")
        #expect(result?.text(grouped: false, locale: french) == "1234617")
    }

    @MainActor @Test func entreeColleLeResultat() {
        let pasteboard = NSPasteboard.withUniqueName()
        let store = ClipStore(folder: .temporaryDirectory.appending(path: UUID().uuidString), pasteboard: pasteboard)
        let model = BarModel(store: store)
        var pasted = false
        model.onPaste = { pasted = true }
        model.query = "1500*2"
        press(36, on: model)
        #expect(pasted)
        #expect(pasteboard.string(forType: .string) == "3000")
        #expect(store.items.first?.title == "3000")
        model.mode = .clipboard // chercher « 2+3 » dans ses copies n'est pas un calcul
        #expect(model.calculation == nil)
    }
}
