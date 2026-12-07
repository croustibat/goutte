import AppKit
import Testing
import UniformTypeIdentifiers

/// Presse-papier et dossier jetables : les tests ne touchent jamais aux vraies copies.
@MainActor
final class ClipStoreTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "goutte-\(UUID().uuidString)")
    private let pasteboard = NSPasteboard.withUniqueName()
    private lazy var store = ClipStore(folder: folder, pasteboard: pasteboard)

    deinit {
        pasteboard.releaseGlobally()
        try? FileManager.default.removeItem(at: folder)
    }

    private func copy(_ contents: [NSPasteboard.PasteboardType: Data]) async {
        _ = store
        let item = NSPasteboardItem()
        contents.forEach { item.setData($1, forType: $0) }
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
        await store.poll()?.value
    }

    private func copy(_ text: String) async { await copy([.string: Data(text.utf8)]) }

    private func image(_ width: Int = 40, _ height: Int = 30) -> NSBitmapImageRep {
        NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                         bytesPerRow: 0, bitsPerPixel: 0)!
    }

    private var titles: [String] { store.items.map(\.title) }
    private var files: [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] }

    @Test func leTexteEstGardeEnEntierEtSurvitAuRedemarrage() async {
        let text = "\n  Première ligne\n" + String(repeating: "é\t", count: 5000)
        await copy(text)
        let reopened = ClipStore(folder: folder, pasteboard: pasteboard)
        await reopened.load()
        #expect(reopened.items.map(\.title) == ["Première ligne"])
        guard case .text(let saved)? = reopened.items.first?.content else { Issue.record("texte attendu"); return }
        #expect(saved == text)
    }

    @Test func uneImageEstGardeeEtRecollable() async throws {
        await copy([.tiff: image().tiffRepresentation!])
        #expect(titles == ["Image 40 × 30"])
        try store.copy(store.items[0])
        #expect(NSBitmapImageRep(data: try #require(pasteboard.data(forType: .png)))?.pixelsWide == 40)
    }

    @Test func imageAvecAdresseOuTexteAvecImage() async {
        let tiff = image().tiffRepresentation!
        await copy([.tiff: tiff, .string: Data("https://exemple.fr/a.png".utf8)]) // Safari
        await copy([.tiff: tiff, .string: Data("12\t30".utf8)]) // Excel
        #expect(titles == ["12\t30", "Image 40 × 30"])
    }

    @Test func lesFichiersSontGardesEtRecollables() async throws {
        let source = FileManager.default.temporaryDirectory.appending(path: "goutte-source-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: source) }
        let urls = ["Devis été.pdf", "comptes.xlsx", "photo.png", "abîmée.png"].map { source.appending(path: $0) }
        for url in urls { try Data("x".utf8).write(to: url) }
        func copyFiles(_ urls: [URL]) async {
            _ = store
            pasteboard.clearContents()
            pasteboard.writeObjects(urls as [NSURL])
            await store.poll()?.value
        }
        await copyFiles(Array(urls[..<3]))
        await copyFiles([urls[3]]) // image illisible : gardée comme un fichier
        await copyFiles([urls[0]])
        #expect(titles == ["Devis été.pdf", "abîmée.png", "Devis été.pdf + 2"])
        #expect(store.search("COMPTES").map(\.title) == ["Devis été.pdf + 2"])

        let reopened = ClipStore(folder: folder, pasteboard: pasteboard)
        await reopened.load()
        #expect(reopened.items.count == 3)

        func pasted() -> [String] {
            (pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL] ?? []).map(\.lastPathComponent)
        }
        let (single, group) = (store.items[0], store.items[2])
        try store.copy(group)
        #expect(pasted() == ["Devis été.pdf", "comptes.xlsx", "photo.png"])
        try FileManager.default.removeItem(at: urls[0])
        try store.copy(group)
        #expect(pasted() == ["comptes.xlsx", "photo.png"])
        // Fichier disparu : erreur, et le presse-papier reste intact.
        #expect(throws: CocoaError.self) { try store.copy(single) }
        #expect(pasted() == ["comptes.xlsx", "photo.png"])
    }

    @Test func lesImagesDuFinderGardentLeurApercu() async throws {
        let source = FileManager.default.temporaryDirectory.appending(path: "goutte-source-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: source) }
        let (photo, logo) = (source.appending(path: "photo.jpg"), source.appending(path: "logo.svg"))
        try Data(#"<svg xmlns="http://www.w3.org/2000/svg" width="24" height="16"><rect width="9" height="9"/></svg>"#.utf8)
            .write(to: logo)
        try image(64, 48).representation(using: .jpeg, properties: [:])!.write(to: photo)
        for url in [logo, photo] {
            await copy([.fileURL: Data(url.absoluteString.utf8), .string: Data(url.lastPathComponent.utf8)])
        }
        #expect(titles == ["Image 64 × 48", "Image 24 × 16"])
        for url in [photo, logo] {
            try store.copy(#require(store.items.first { $0.title == (url == photo ? "Image 64 × 48" : "Image 24 × 16") }))
            #expect(pasteboard.string(forType: .fileURL) == url.absoluteString)
            #expect(pasteboard.data(forType: .tiff) != nil)
        }
    }

    @Test func lesMotsDePasseEtLesBlancsSontIgnores() async {
        await copy([.string: Data("secret".utf8), .init("org.nspasteboard.ConcealedType"): Data()])
        await copy(" \n ")
        #expect(titles.isEmpty)
        #expect(files.isEmpty)
    }

    @Test func recopierRemonteSansDoubler() async throws {
        for text in ["a", "b", "a"] { await copy(text) }
        #expect(titles == ["a", "b"])
        try store.copy(store.items[1])
        #expect(titles == ["b", "a"])
        #expect(store.poll() == nil) // notre propre écriture n'est pas une nouvelle copie
    }

    @Test func supprimerEffaceLesFichiers() async {
        await copy([.tiff: image().tiffRepresentation!])
        #expect(files.count == 2)
        store.delete(store.items[0])
        #expect(files.isEmpty)
    }

    @Test func laRechercheIgnoreLesAccentsEtTrouveLesImages() async {
        await copy("ligne 1\nDéjà vu")
        await copy([.tiff: image().tiffRepresentation!])
        #expect(store.search("deja").map(\.title) == ["ligne 1"])
        #expect(store.search("image").map(\.title) == ["Image 40 × 30"])
    }

    @Test func lesLimitesRetirentLesPlusAnciennes() {
        func items(_ count: Int, bytes: Int = 1, every: TimeInterval = 1) -> [ClipItem] {
            (0..<count).map {
                ClipItem(id: "\($0)", date: .now - Double($0) * every, source: nil, bytes: bytes, content: .text("x"))
            }
        }
        #expect(ClipStore.keptCount(items(1200)) == 1000)
        #expect(ClipStore.keptCount(items(20, bytes: 50_000_000)) == 10)
        #expect(ClipStore.keptCount(items(60, every: 86_401)) == 30) // un jour et une seconde : jamais pile à la limite
    }

    @Test func auClavierEntreeColleEtCommandeRetourSupprime() async {
        for text in ["un", "deux", "trois"] { await copy(text) }
        let model = BarModel(store: store)
        var pasted = 0
        model.onPaste = { pasted += 1 }
        model.mode = .clipboard
        press(125, on: model)
        press(51, .command, on: model)
        #expect(model.clips.map(\.title) == ["trois", "un"])
        #expect(model.selection == 1)
        press(36, on: model)
        #expect(pasted == 1)
        #expect(pasteboard.string(forType: .string) == "un")
    }

    @Test func ouvertDirectementLaLigneViseeNeSautePas() async {
        for text in ["un", "deux", "trois"] { await copy(text) }
        let model = BarModel(store: store)
        let scan = model.reset(to: .clipboard)
        #expect(model.clips.count == 3)
        press(125, on: model)
        await scan.value // la liste des apps arrive après la première flèche
        #expect(model.mode == .clipboard && model.selection == 1)
    }
}
