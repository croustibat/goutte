import Foundation

/// « mdp » tapé dans la barre, ou « mdp 32 » pour choisir la longueur.
enum Password {
    /// Sans I, O, l, 0 et 1, qu'on confond en recopiant. Ces symboles passent aussi dans une URL ou un fichier .env.
    static let classes = ["ABCDEFGHJKLMNPQRSTUVWXYZ", "abcdefghijkmnopqrstuvwxyz", "23456789", "!*-_"]

    /// Nil si le texte ne demande pas de mot de passe.
    static func length(in text: String) -> Int? {
        guard let match = text.trimmingCharacters(in: .whitespaces).wholeMatch(of: #/(?i)mdp\s*([0-9]{0,3})/#) else { return nil }
        return min(max(Int(match.1) ?? 20, 8), 64)
    }

    static func generate(length: Int) -> String {
        let all = classes.joined()
        while true {
            // randomElement() tire dans le générateur sûr du système.
            let password = String((0..<length).map { _ in all.randomElement()! })
            // Beaucoup de sites exigent au moins un caractère de chaque sorte.
            if classes.allSatisfy({ !Set($0).isDisjoint(with: password) }) { return password }
        }
    }
}
