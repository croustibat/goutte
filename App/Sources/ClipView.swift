import SwiftUI
import UniformTypeIdentifiers

/// La copie sélectionnée, en entier.
struct ClipPreview: View {
    let item: ClipItem
    let store: ClipStore

    var body: some View {
        VStack(spacing: 0) {
            switch item.content {
            case .text(let text):
                FullText(text: text)
            case .image(let picture):
                // Une petite image reste nette à sa taille ; un SVG s'agrandit sans perte.
                let isVector = picture.type == UTType.svg.identifier
                ClipImage(file: store.file(of: picture), maxPixel: 1200)
                    .frame(maxWidth: isVector ? .infinity : CGFloat(picture.width),
                           maxHeight: isVector ? .infinity : CGFloat(picture.height))
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityLabel(item.title)
            }
            HStack {
                Text(details)
                Spacer()
                Text(AXIsProcessTrusted() ? "↩ Coller" : "↩ Copier")
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .padding(.horizontal, 16)
            .frame(height: 36)
        }
    }

    private var details: String {
        let size = switch item.content {
        case .text(let text): "\(text.count.formatted()) caractères"
        case .image(let picture): "\(picture.width) × \(picture.height)"
        }
        return [item.source, item.date.formatted(.relative(presentation: .named)), size]
            .compactMap(\.self).joined(separator: " · ")
    }
}

struct ClipImage: View {
    let file: URL
    let maxPixel: Int
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if let image { Image(decorative: image, scale: 1).resizable().scaledToFit() }
        }
        .task(id: file) {
            image = await Task.detached { [file, maxPixel] in Self.thumbnail(of: file, maxPixel: maxPixel) }.value
        }
    }

    nonisolated private static func thumbnail(of file: URL, maxPixel: Int) -> CGImage? {
        if let source = CGImageSourceCreateWithURL(file as CFURL, nil),
           let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
               kCGImageSourceCreateThumbnailFromImageAlways: true,
               kCGImageSourceCreateThumbnailWithTransform: true,
               kCGImageSourceThumbnailMaxPixelSize: maxPixel,
           ] as CFDictionary) {
            return image
        }
        // SVG : ImageIO ne le lit pas, AppKit si.
        guard let image = NSImage(contentsOf: file) else { return nil }
        let scale = CGFloat(maxPixel) / max(image.size.width, image.size.height, 1)
        var rect = CGRect(x: 0, y: 0, width: image.size.width * scale, height: image.size.height * scale)
        return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
}

/// NSTextView : le `Text` de SwiftUI se fige sur les textes de plusieurs milliers de lignes.
private struct FullText: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        if let view = scroll.documentView as? NSTextView {
            view.isEditable = false
            view.isSelectable = false // sinon un clic retire le clavier au champ de recherche
            view.drawsBackground = false
            view.font = .systemFont(ofSize: 14)
            view.textColor = .labelColor
            view.textContainerInset = NSSize(width: 11, height: 14)
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? NSTextView, view.string != text else { return }
        view.string = text
        view.scroll(.zero)
    }
}
