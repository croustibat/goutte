import Foundation

/// « mdp » (ou « pw ») tapé dans la barre, ou « mdp 32 » pour une longueur ponctuelle.
struct Password {
    struct Options: Equatable {
        static let lengths = 8...64
        var length = 20
        var symbols = true
    }

    /// Sans I, O, l, 0 et 1, qu'on confond en recopiant.
    static let lettersAndDigits = ["ABCDEFGHJKLMNPQRSTUVWXYZ", "abcdefghijkmnopqrstuvwxyz", "23456789"]
    /// Ceux-là passent aussi dans une URL ou un fichier .env.
    static let symbols = "!*-_"

    let options: Options
    let text: String

    init(_ options: Options) {
        self.options = options
        let classes = Self.lettersAndDigits + (options.symbols ? [Self.symbols] : [])
        let all = classes.joined()
        var text: String
        repeat {
            // randomElement() tire dans le générateur sûr du système.
            text = String((0..<options.length).map { _ in all.randomElement()! })
            // Beaucoup de sites exigent au moins un caractère de chaque sorte.
        } while classes.contains { Set($0).isDisjoint(with: text) }
        self.text = text
    }

    /// Nil si le texte ne demande pas de mot de passe.
    static func options(in text: String, saved: Options) -> Options? {
        guard let match = text.trimmingCharacters(in: .whitespaces).wholeMatch(of: #/(?i)(?:mdp|pw)\s*([0-9]{0,3})/#) else { return nil }
        var options = saved
        options.length = min(max(Int(match.1) ?? saved.length, Options.lengths.lowerBound), Options.lengths.upperBound)
        return options
    }
}
