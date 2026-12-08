import SwiftUI

struct BarView: View {
    @Bindable var model: BarModel
    @State private var opened = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let height: CGFloat = 56
    private static let gap: CGFloat = 10
    private static let rootWidth: CGFloat = 640
    /// Goutte cachée dans la barre, avant de sortir.
    private static let seed: CGFloat = 32
    private static let buttons: [BarMode] = [.apps, .clipboard]

    private var detached: Bool { opened && model.isIdle }
    /// Le presse-papier a besoin de place pour montrer la copie en entier.
    private var width: CGFloat { model.mode == .clipboard ? 880 : Self.rootWidth }
    private var barWidth: CGFloat {
        detached ? width - CGFloat(Self.buttons.count) * (Self.height + Self.gap) : width
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { model.onClose() }
                .accessibilityHidden(true)
            // Collant pendant le mouvement (long filet entre les gouttes), égal à l'écart au repos : ronds nets et séparés.
            GlassEffectContainer(spacing: detached ? Self.gap : Self.gap * 2.2) {
                ZStack(alignment: .topLeading) {
                    bar
                    ForEach(Array(Self.buttons.enumerated()), id: \.element) { index, mode in
                        drop(mode, index: index)
                    }
                }
                .frame(width: width, alignment: .topLeading)
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.3), value: width)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25).delay(detached ? 0.25 : 0), value: detached)
            .padding(.top, 30)
        }
        .task {
            // La barre se montre entière avant de lâcher ses gouttes, sinon l'œil rate le départ.
            if !reduceMotion { try? await Task.sleep(for: .milliseconds(120)) }
            opened = true
        }
    }

    private var bar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: model.mode.symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 26)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                TextField(model.mode.title, text: $model.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22))
            }
            .padding(.horizontal, 18)
            .frame(height: Self.height)
            if !model.isIdle { ResultsView(model: model) }
        }
        .frame(width: barWidth)
        .clipShape(.rect(cornerRadius: Self.height / 2))
        .glassEffect(.regular, in: .rect(cornerRadius: Self.height / 2))
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.35), value: barWidth)
    }

    /// Reprend l'animation de Spotlight sous macOS 26 : la barre se rétracte, les gouttes sortent petites de son bout,
    /// grossissent en s'éloignant, puis l'icône devient nette.
    private func drop(_ mode: BarMode, index: Int) -> some View {
        let step = Self.height + Self.gap
        // Toutes partent de la place du premier rond. Compté depuis le centre, qui ne bouge pas quand la barre s'élargit.
        let source = width / 2 + Self.rootWidth / 2 - CGFloat(Self.buttons.count) * step + Self.gap
        let size = detached ? Self.height : Self.seed
        let focused = detached && model.focus == mode
        let delay = detached ? Double(index) * 0.08 : 0
        return Button { model.mode = mode } label: {
            Image(systemName: mode.symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(focused ? .white : .primary)
                // Portée limitée au flou : la position de l'icône doit suivre le ressort de sa goutte.
                .animation(reduceMotion ? nil : .easeOut(duration: detached ? 0.2 : 0.08).delay(detached ? delay + 0.2 : 0)) {
                    $0.blur(radius: detached ? 0 : 8).opacity(detached ? 1 : 0)
                }
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(focused ? .accentColor : nil).interactive(), in: .circle)
        .frame(width: Self.height, height: Self.height)
        .offset(x: detached ? source + CGFloat(index) * step : source)
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.25).delay(delay), value: detached)
        .allowsHitTesting(detached)
        .accessibilityLabel(mode.title)
        .accessibilityHidden(!detached)
        .accessibilityAddTraits(focused ? .isSelected : [])
        .help("\(mode.title) (\(mode == .apps ? "⌘1" : "⌘4"))")
    }
}

private struct ResultsView: View {
    let model: BarModel

    var body: some View {
        Divider().padding(.horizontal, 18)
        if model.mode == .clipboard {
            clipboard
        } else if model.results.isEmpty {
            message("Aucune app trouvée")
        } else if case .password(let password)? = model.results.first {
            list(0..<1)
            PasswordOptions(model: model, options: password.options)
            if model.results.count > 1 {
                Divider().padding(.horizontal, 18)
                list(1..<model.results.count)
            }
        } else {
            list(0..<model.results.count)
        }
    }

    private func list(_ rows: Range<Int>) -> some View {
        ResultList(items: Array(model.results[rows]), selection: model.selection - rows.lowerBound, visibleRows: 8,
                   title: \.title, font: font) { index in
            model.open(model.results[rows.lowerBound + index])
        } icon: { result in
            switch result {
            case .calculation: Image(systemName: "equal").font(.system(size: 18, weight: .medium))
            case .password: Image(systemName: "key").font(.system(size: 18, weight: .medium))
            case .app(let app): Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path)).resizable()
            }
        }
    }

    private func font(_ result: BarResult) -> Font {
        switch result {
        case .calculation: .system(size: 22)
        // Plus petit s'il est long : on doit le voir en entier.
        case .password(let password): .system(size: password.options.length > 36 ? 13 : 22, design: .monospaced)
        case .app: .system(size: 15)
        }
    }

    @ViewBuilder private var clipboard: some View {
        if model.clipsBlocked {
            Button("macOS bloque la lecture du presse-papier. Entrée ouvre les réglages : choisissez « Autoriser » pour Goutte.") {
                model.openPasteboardSettings()
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .frame(height: 60)
        } else if model.clips.isEmpty {
            message(model.query.isEmpty ? "Rien de copié pour l’instant" : "Aucune copie trouvée")
        } else {
            HStack(spacing: 0) {
                ResultList(items: model.clips, selection: model.selection, visibleRows: 10, title: \.title) { index in
                    model.select(index)
                    if NSApp.currentEvent?.clickCount == 2 { model.pasteSelection() }
                } icon: { clip in
                    switch clip.content {
                    case .text: Image(systemName: "text.alignleft")
                    case .image(let picture): ClipImage(file: model.store.file(of: picture), maxPixel: 60)
                    case .files(let urls): Image(nsImage: NSWorkspace.shared.icon(forFile: urls[0].path)).resizable()
                    }
                }
                .frame(width: 300)
                .frame(maxHeight: .infinity, alignment: .top)
                Divider().padding(.vertical, 12)
                if model.clips.indices.contains(model.selection) {
                    ClipPreview(item: model.clips[model.selection], store: model.store)
                }
            }
            .frame(height: 10 * ResultMetrics.rowHeight + 16)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text).foregroundStyle(.secondary).frame(maxWidth: .infinity).frame(height: 60)
    }
}

/// Chaque réglage montre sa touche : ← → pour la longueur, Tab pour les caractères spéciaux.
private struct PasswordOptions: View {
    let model: BarModel
    let options: Password.Options

    var body: some View {
        HStack(spacing: 8) {
            key("arrow.left", "Raccourcir") { model.resizePassword(by: -1) }
                .disabled(options.length == Password.Options.lengths.lowerBound)
            Text("\(options.length) caractères").monospacedDigit()
            key("arrow.right", "Allonger") { model.resizePassword(by: 1) }
                .disabled(options.length == Password.Options.lengths.upperBound)
            Spacer()
            Button { model.togglePasswordSymbols() } label: {
                HStack(spacing: 8) {
                    keycap("arrow.right.to.line")
                    Text("Caractères spéciaux")
                    Image(systemName: options.symbols ? "checkmark.circle.fill" : "circle")
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Caractères spéciaux")
            .accessibilityValue(options.symbols ? "Activés" : "Désactivés")
        }
        .font(.system(size: 13))
        .padding(.leading, 60) // aligné sur le mot de passe
        .padding(.trailing, 18)
        .padding(.bottom, 12)
    }

    private func key(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { keycap(symbol) }.buttonStyle(.plain).accessibilityLabel(label)
    }

    private func keycap(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .frame(width: 26, height: 22)
            .background(.primary.opacity(0.1), in: .rect(cornerRadius: 6))
            .contentShape(Rectangle())
    }
}

private enum ResultMetrics {
    static let rowHeight: CGFloat = 44
}

private struct ResultList<Item: Identifiable, Icon: View>: View {
    let items: [Item]
    let selection: Int
    let visibleRows: Int
    let title: (Item) -> String
    var font: (Item) -> Font = { _ in .system(size: 15) }
    let action: (Int) -> Void
    @ViewBuilder let icon: (Item) -> Icon

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        row(item, selected: index == selection) { action(index) }
                            .frame(height: ResultMetrics.rowHeight)
                    }
                }
                .padding(.horizontal, 8)
            }
            .contentMargins(.vertical, 8, for: .scrollContent)
            .scrollIndicators(.never)
            .frame(height: CGFloat(min(items.count, visibleRows)) * ResultMetrics.rowHeight + 16)
            .onChange(of: selection) { _, index in
                if items.indices.contains(index) { proxy.scrollTo(items[index].id) }
            }
        }
    }

    private func row(_ item: Item, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                icon(item).frame(width: 30, height: 30)
                Text(title(item)).font(font(item)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(maxHeight: .infinity)
            .foregroundStyle(selected ? .white : .primary)
            .background(selected ? Color.accentColor : .clear, in: .rect(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
