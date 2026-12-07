import Foundation

/// Calcul tapé dans la barre : « 12*8 », « (3,5 + 2) x 4 », « 100+20% », « 2^10 ».
struct Calculation: Identifiable {
    let id = "calcul"
    let value: Decimal

    /// Nil si le texte n'est pas un calcul, pour laisser la place à la recherche d'apps.
    init?(_ text: String) {
        // Une limite courte : chaque parenthèse ouverte occupe la pile.
        guard text.count <= 200 else { return nil }
        let symbols: [Character: Character] = ["×": "*", "x": "*", "X": "*", "÷": "/", "−": "-", ",": "."]
        var typed = text.filter { !$0.isWhitespace }.map { symbols[$0] ?? $0 }
        // Frappe en cours (« 12*8+ ») ou « = » réflexe : le dernier résultat reste affiché.
        while let last = typed.last, "+-*/^(=".contains(last) { typed.removeLast() }

        var parser = Parser(rest: typed[...])
        guard var exact = parser.sum(), parser.rest.isEmpty, parser.computed,
              exact.isFinite, abs(exact) < Parser.limit else { return nil }
        // Efface le reste des divisions qui ne tombent pas juste : 10/3*3 − 10 vaut 0.
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, 20, .plain)
        value = rounded
    }

    /// « 1 234,5 » à l'écran ; sans espaces pour coller, sinon les tableurs y voient du texte.
    func text(grouped: Bool, locale: Locale = .current) -> String {
        value.formatted(.number.locale(locale).grouping(grouped ? .automatic : .never)
            .precision(abs(value) < 1 ? .significantDigits(1...10) : .fractionLength(0...10)))
    }
}

private struct Parser {
    /// Au-delà, Decimal (38 chiffres) ne garantit plus un résultat exact.
    static let limit = Decimal(sign: .plus, exponent: 30, significand: 1)

    struct Term {
        var value: Decimal
        var isPercent = false
    }

    var rest: ArraySlice<Character>
    /// Au moins une opération : « 12 » ou « -5 » ne sont pas des calculs.
    var computed = false

    private mutating func take(_ symbols: String) -> Character? {
        guard let next = rest.first, symbols.contains(next) else { return nil }
        return rest.removeFirst()
    }

    mutating func sum() -> Decimal? {
        guard var total = product()?.value else { return nil }
        while let symbol = take("+-") {
            guard let term = product() else { return nil }
            // Comme une calculette : 100 + 20 % = 120.
            let amount = term.isPercent ? total * term.value : term.value
            total = symbol == "+" ? total + amount : total - amount
            computed = true
        }
        return total
    }

    private mutating func product() -> Term? {
        guard var left = signed() else { return nil }
        while let symbol = take("*/") {
            guard let right = signed(), symbol == "*" || right.value != 0 else { return nil }
            left = Term(value: symbol == "*" ? left.value * right.value : left.value / right.value)
            computed = true
        }
        return left
    }

    private mutating func signed() -> Term? {
        guard let sign = take("+-") else { return power() }
        guard var term = signed() else { return nil }
        if sign == "-" { term.value.negate() }
        return term
    }

    private mutating func power() -> Term? {
        guard let base = atom() else { return nil }
        guard take("^") != nil else { return base }
        guard let exponent = signed()?.value else { return nil }
        computed = true
        if let whole = Int(exactly: exponent as NSDecimalNumber), 0...200 ~= whole {
            return Term(value: pow(base.value, whole))
        }
        let result = pow(Double(truncating: base.value as NSDecimalNumber), Double(truncating: exponent as NSDecimalNumber))
        return abs(result) < 1e30 ? Term(value: Decimal(result)) : nil // faux aussi pour « pas un nombre »
    }

    private mutating func atom() -> Term? {
        var term: Term
        if take("(") != nil {
            guard let value = sum(), take(")") != nil || rest.isEmpty else { return nil }
            term = Term(value: value)
        } else {
            let digits = rest.prefix { "0123456789.".contains($0) }
            // Decimal(string:) lirait « 1.2 » dans « 1.2.3 ».
            guard digits.contains(where: { $0 != "." }), digits.count(where: { $0 == "." }) <= 1,
                  let value = Decimal(string: String(digits), locale: Locale(identifier: "en_US_POSIX")) else { return nil }
            rest = rest.dropFirst(digits.count)
            term = Term(value: value)
        }
        while take("%") != nil { term = Term(value: term.value / 100, isPercent: true) }
        return term
    }
}
