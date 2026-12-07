import SwiftUI

struct BarView: View {
    @Bindable var model: BarModel
    @State private var opened = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let width: CGFloat = 640
    private static let height: CGFloat = 56
    private static let gap: CGFloat = 10
    private static let buttons: [BarMode] = [.apps, .clipboard]

    private var detached: Bool { opened && model.isIdle }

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
                .frame(width: Self.width, alignment: .topLeading)
            }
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
        .frame(width: detached ? Self.width - CGFloat(Self.buttons.count) * (Self.height + Self.gap) : Self.width)
        .clipShape(.rect(cornerRadius: Self.height / 2))
        .glassEffect(.regular, in: .rect(cornerRadius: Self.height / 2))
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.3), value: detached)
    }

    private func drop(_ mode: BarMode, index: Int) -> some View {
        let fromEnd = CGFloat(Self.buttons.count - 1 - index)
        let end = Self.width - Self.height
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
    private static let rowHeight: CGFloat = 44

    var body: some View {
        Divider().padding(.horizontal, 18)
        if model.mode == .clipboard {
            message("L’historique arrive à l’étape 2.")
        } else if model.results.isEmpty {
            message("Aucune app trouvée")
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(model.results.enumerated()), id: \.element.id) { index, app in
                            AppRow(app: app, selected: index == model.selection) { model.launch(app) }
                                .frame(height: Self.rowHeight)
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .contentMargins(.vertical, 8, for: .scrollContent)
                .scrollIndicators(.never)
                .frame(height: CGFloat(min(model.results.count, 8)) * Self.rowHeight + 16)
                .onChange(of: model.selection) { _, index in
                    if model.results.indices.contains(index) { proxy.scrollTo(model.results[index].id) }
                }
            }
        }
    }

    private func message(_ text: String) -> some View {
        Text(text).foregroundStyle(.secondary).frame(maxWidth: .infinity).frame(height: 60)
    }
}

private struct AppRow: View {
    let app: AppItem
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                    .resizable()
                    .frame(width: 30, height: 30)
                Text(app.name).font(.system(size: 15))
                Spacer()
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
