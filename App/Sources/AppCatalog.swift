import CoreServices
import Foundation

struct AppItem: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    var lastUsed = Date.distantPast

    var id: URL { url }
    /// « System Settings » reste trouvable même si l'app s'affiche « Réglages Système ».
    var fileName: String { url.deletingPathExtension().lastPathComponent }
}

enum AppCatalog {
    static func scan() -> [AppItem] {
        let files = FileManager.default
        var urls = [URL(filePath: "/System/Library/CoreServices/Finder.app")]
        let roots = [
            URL(filePath: "/Applications"),
            URL(filePath: "/System/Applications"),
            URL(filePath: "/System/Cryptexes/App/System/Applications"), // Safari vit ici
            files.homeDirectoryForCurrentUser.appending(path: "Applications"),
        ]
        for root in roots {
            guard let entries = files.enumerator(
                at: root, includingPropertiesForKeys: nil,
                options: [.skipsPackageDescendants, .skipsHiddenFiles]
            ) else { continue }
            for case let url as URL in entries {
                if url.pathExtension == "app" { urls.append(url) }
                if entries.level >= 2 { entries.skipDescendants() }
            }
        }
        return urls.map { url in
            let shown = files.displayName(atPath: url.path)
            let item = MDItemCreateWithURL(nil, url as CFURL)
            return AppItem(
                url: url,
                name: shown.hasSuffix(".app") ? String(shown.dropLast(4)) : shown,
                lastUsed: item.flatMap { MDItemCopyAttribute($0, kMDItemLastUsedDate) as? Date } ?? .distantPast
            )
        }
    }

    /// Meilleure correspondance d'abord, puis les apps les plus lancées, puis les plus récentes.
    /// Une requête vide renvoie tout.
    static func search(_ query: String, in apps: [AppItem], launches: [String: Int]) -> [AppItem] {
        let query = fold(query.trimmingCharacters(in: .whitespaces))
        return apps
            .compactMap { app in
                [app.name, app.fileName].compactMap { rank(query, in: $0) }.min().map { (app, $0) }
            }
            .sorted { a, b in
                if a.1 != b.1 { return a.1 < b.1 }
                let (countA, countB) = (launches[a.0.url.path] ?? 0, launches[b.0.url.path] ?? 0)
                if countA != countB { return countA > countB }
                if a.0.lastUsed != b.0.lastUsed { return a.0.lastUsed > b.0.lastUsed }
                return a.0.name.localizedStandardCompare(b.0.name) == .orderedAscending
            }
            .map(\.0)
    }

    /// 0 : nom exact ; 1 : début du nom, d'un mot, ou initiales ; 2 : ailleurs dans le nom.
    private static func rank(_ query: String, in name: String) -> Int? {
        let name = fold(name)
        if query.isEmpty || name == query { return 0 }
        let words = name.split { !$0.isLetter && !$0.isNumber }
        let initials = String(words.compactMap(\.first))
        if name.hasPrefix(query) || initials.hasPrefix(query) || words.contains(where: { $0.hasPrefix(query) }) {
            return 1
        }
        return name.contains(query) ? 2 : nil
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
