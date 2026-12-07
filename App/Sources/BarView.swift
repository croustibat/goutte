import SwiftUI

struct BarView: View {
    @Bindable var model: BarModel
    @State private var opened = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let height: CGFloat = 56
    private static let gap: CGFloat = 10
    private static let buttons: [BarMode] = [.apps, .clipboard]

    private var detached: Bool { opened && model.isIdle }
    /// Le presse-papier a besoin de place pour montrer la copie en entier.
    private var width: CGFloat { model.mode == .clipboard ? 880 : 640 }
    private var barWidth: CGFloat {
        detached ? width - CGFloat(Self.buttons.count) * (Self.height + Self.gap) : width
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { model.onClose() }
                .accessibilityHidden(true)
            // Même espacement que la mise en page : les gouttes fusionnent en mouvement, jamais au repos.
            GlassEffectContainer(spacing: Self.gap) {
                ZStack(alignment: .topLeading) {
                    bar
                    ForEach(Array(Self.buttons.enumerated()), id: \.element) { index, mode in
                        drop(mode, index: index)
                    }
                }
                .frame(width: width, alignment: .topLeading)
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.3), value: width)
            .padding(.top, 30)
        }
        .onAppear { opened = true }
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
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.3), value: barWidth)
    }

    private func drop(_ mode: BarMode, index: Int) -> some View {
        let fromEnd = CGFloat(Self.buttons.count - 1 - index)
        let end = width - Self.height
        let focused = model.focus == mode
        return Button { model.mode = mode } label: {
            Image(systemName: mode.symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(focused ? .white : .primary)
                .opacity(detached ? 1 : 0)
                .frame(width: Self.height, height: Self.height)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(focused ? .accentColor : nil).interactive(), in: .circle)
        .offset(x: detached ? end - fromEnd * (Self.height + Self.gap) : end)
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.35).delay(Double(index) * 0.04), value: detached)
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
        } else {
            ResultList(items: model.results, selection: model.selection, visibleRows: 8, title: \.name) { index in
                model.launch(model.results[index])
            } icon: { app in
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path)).resizable()
            }
        }
    }

    @ViewBuilder private var clipboard: some View {
        if model.clipsBlocked {
            Button("macOS bloque la lecture du presse-papier. Entrée ouvre les réglages : choisis « Autoriser » pour Goutte.") {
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

private enum ResultMetrics {
    static let rowHeight: CGFloat = 44
}

private struct ResultList<Item: Identifiable, Icon: View>: View {
    let items: [Item]
    let selection: Int
    let visibleRows: Int
    let title: (Item) -> String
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
                Text(title(item)).font(.system(size: 15)).lineLimit(1)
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
