import Foundation
import Testing

struct AppCatalogTests {
    private let apps = [
        app("Réglages Système", file: "System Settings"),
        app("Visual Studio Code"),
        app("Codex", lastUsed: 100),
        app("Mail"),
        app("LiquidMail", lastUsed: 900),
        app("Slack", lastUsed: 500),
    ]

    private static func app(_ name: String, file: String? = nil, lastUsed: Double = 0) -> AppItem {
        AppItem(url: URL(filePath: "/Applications/\(file ?? name).app"), name: name,
                lastUsed: Date(timeIntervalSince1970: lastUsed))
    }

    private func names(_ query: String, launches: [String: Int] = [:]) -> [String] {
        AppCatalog.search(query, in: apps, launches: launches).map(\.name)
    }

    @Test func ignoreAccentsEtMajuscules() { #expect(names("REGLA") == ["Réglages Système"]) }
    @Test func trouveParNomDeFichier() { #expect(names("settings") == ["Réglages Système"]) }
    @Test func trouveParInitiales() { #expect(names("vsc") == ["Visual Studio Code"]) }
    @Test func nomExactAvantLeReste() { #expect(names("mail") == ["Mail", "LiquidMail"]) }
    @Test func aucunResultat() { #expect(names("zzz").isEmpty) }

    @Test func lesPlusLanceesRemontent() {
        #expect(names("cod") == ["Codex", "Visual Studio Code"])
        #expect(names("cod", launches: ["/Applications/Visual Studio Code.app": 3])
            == ["Visual Studio Code", "Codex"])
    }

    @Test func requeteVideRenvoieToutParRecence() {
        #expect(names(" ").count == apps.count)
        #expect(names("").first == "LiquidMail")
    }

    @Test func leScanTrouveLesAppsDuSysteme() {
        let found = AppCatalog.scan()
        #expect(found.contains { $0.fileName == "Finder" })
        #expect(found.contains { $0.fileName == "Safari" })
        #expect(found.contains { $0.url.path == "/System/Applications/Utilities/Terminal.app" })
        #expect(Set(found.map(\.id)).count == found.count)
    }
}
