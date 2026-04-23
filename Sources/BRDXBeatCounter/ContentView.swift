import SwiftUI
import AppKit

enum AppMode: String, CaseIterable, Identifiable {
    case beats, sons
    var id: String { rawValue }
    var label: String {
        switch self {
        case .beats: return "BEATS"
        case .sons:  return "SONS"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: BeatStore
    @EnvironmentObject var recStore: RecordingStore
    @Binding var mode: AppMode

    @State private var sortOrder: [KeyPathComparator<BeatItem>] = [
        KeyPathComparator(\.sortNumber, order: .reverse)
    ]
    @State private var selection: BeatItem.ID?

    private var sortedItems: [BeatItem] {
        let base = store.filter.isEmpty
            ? store.items
            : store.items.filter { $0.name.localizedCaseInsensitiveContains(store.filter) }
        return base.sorted(using: sortOrder)
    }

    var body: some View {
        VStack(spacing: 0) {
            ModeSwitcher(mode: $mode)
            Divider()

            switch mode {
            case .beats:    beatsBody
            case .sons:     RecordingsView().environmentObject(recStore)
            }
        }
        .background(Color(red: 0.04, green: 0.04, blue: 0.045))
        .preferredColorScheme(.dark)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 8) {
                    LogoView().frame(width: 18, height: 18)
                    Text("BRDX").fontWeight(.bold)
                    Text(mode == .beats ? "BeatCounter" : "Sons").foregroundStyle(.secondary)
                }
            }
            ToolbarItemGroup(placement: .primaryAction) {
                switch mode {
                case .beats:
                    Button { store.pickFolder() } label: {
                        Label("Abrir Pasta", systemImage: "folder")
                    }.help("Escolher pasta de projetos (⌘O)")

                    Button { store.rescan() } label: {
                        Label("Recarregar", systemImage: "arrow.clockwise")
                    }.help("Recarregar (⌘R)")

                    Button { store.markAllDone() } label: {
                        Label("Marcar todos", systemImage: "checkmark.circle.fill")
                    }
                    .help("Marcar todos como feitos (⌘⇧D)")
                    .disabled(store.items.isEmpty)

                case .sons:
                    Button { recStore.pickRoot() } label: {
                        Label("Pasta de sons", systemImage: "folder.badge.waveform")
                    }.help("Escolher pasta de gravações")

                    Button { recStore.rescan() } label: {
                        Label("Recarregar", systemImage: "arrow.clockwise")
                    }.help("Recarregar (⌘R)")
                }
            }
        }
    }

    // MARK: - Beats body (original content)

    @ViewBuilder
    private var beatsBody: some View {
        VStack(spacing: 0) {
            CounterStrip()
                .frame(height: 150)

            Divider()

            SearchBar()

            Divider()

            Table(sortedItems, selection: $selection, sortOrder: $sortOrder) {
                TableColumn("Nº", value: \.sortNumber) { item in
                    HStack(spacing: 6) {
                        Text(item.number.map { String(format: "%03d", $0) } ?? "—")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(isLatest(item) ? Color(red: 1.0, green: 0.45, blue: 0.25) : .primary)
                        if isLatest(item) {
                            Text("ÚLTIMO")
                                .font(.system(size: 8.5, weight: .bold))
                                .tracking(1)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1.5)
                                .background(Color(red: 1.0, green: 0.31, blue: 0.17).opacity(0.18))
                                .foregroundStyle(Color(red: 1.0, green: 0.5, blue: 0.3))
                                .cornerRadius(3)
                        }
                    }
                }
                .width(min: 84, ideal: 100, max: 120)

                TableColumn("Nome", value: \.name) { item in
                    HStack(spacing: 6) {
                        Image(systemName: item.isDirectory ? "folder.fill" : "doc")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                        Text(item.name)
                            .font(.system(size: 12.5))
                            .strikethrough(item.done)
                            .foregroundStyle(item.done ? .secondary : .primary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        store.openProject(for: item)
                    }
                    .help("Duplo-clique para abrir em FL Studio")
                }

                TableColumn("Data", value: \.sortDate) { item in
                    Text(item.displayDateString)
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .help(fullDate(for: item))
                }
                .width(min: 80, ideal: 90, max: 110)

                TableColumn("", value: \.sortDone) { item in
                    HStack {
                        Spacer()
                        Button {
                            if let idx = store.items.firstIndex(where: { $0.id == item.id }) {
                                store.toggleDone(at: idx)
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(item.done ? Color(red: 0.18, green: 0.88, blue: 0.48) : Color.clear)
                                Circle()
                                    .stroke(item.done ? Color.clear : Color.white.opacity(0.22), lineWidth: 1.5)
                                if item.done {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(Color(red: 0.03, green: 0.16, blue: 0.08))
                                }
                            }
                            .frame(width: 18, height: 18)
                        }
                        .buttonStyle(.plain)
                        Spacer()
                    }
                }
                .width(40)
            }
            .tableStyle(.inset(alternatesRowBackgrounds: true))
            .onChange(of: selection) { _, newID in
                if let id = newID,
                   let idx = store.items.firstIndex(where: { $0.id == id }) {
                    store.setActive(idx)
                }
            }
            .contextMenu(forSelectionType: BeatItem.ID.self) { ids in
                if let id = ids.first, let item = store.items.first(where: { $0.id == id }) {
                    Button("Abrir projeto") { store.openProject(for: item) }
                    Button("Mostrar no Finder") { store.revealInFinder(item.url) }
                    Divider()
                    Button(item.done ? "Desmarcar" : "Marcar como feito") {
                        if let idx = store.items.firstIndex(where: { $0.id == id }) {
                            store.toggleDone(at: idx)
                        }
                    }
                }
            } primaryAction: { ids in
                if let id = ids.first, let item = store.items.first(where: { $0.id == id }) {
                    store.openProject(for: item)
                }
            }

            FooterBar()
        }
    }

    private func isLatest(_ item: BeatItem) -> Bool {
        item.number != nil && item.number == store.lastExistingNumber
    }

    private static let longDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .long
        f.timeStyle = .short
        f.locale = Locale(identifier: "pt_PT")
        return f
    }()

    private func fullDate(for item: BeatItem) -> String {
        guard let d = item.displayDate else { return "" }
        let kind = item.createdAt != nil ? "criado" : "modificado"
        return "\(kind): \(Self.longDateFormatter.string(from: d))"
    }
}

// MARK: - Mode switcher

struct ModeSwitcher: View {
    @Binding var mode: AppMode
    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppMode.allCases) { m in
                Button {
                    mode = m
                } label: {
                    Text(m.label)
                        .font(.system(size: 11, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(mode == m ? .primary : .secondary)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 11)
                        .overlay(
                            Rectangle()
                                .frame(height: 2)
                                .foregroundStyle(mode == m
                                    ? Color(red: 1.0, green: 0.31, blue: 0.17)
                                    : Color.clear),
                            alignment: .bottom
                        )
                }
                .buttonStyle(.plain)
                .background(
                    Rectangle()
                        .fill(mode == m ? Color.white.opacity(0.04) : Color.clear)
                )
            }
            Spacer()
        }
        .background(Color.black.opacity(0.2))
    }
}

// MARK: - Brand logo

struct LogoView: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(LinearGradient(
                colors: [Color(red: 1.0, green: 0.31, blue: 0.17), Color(red: 1.0, green: 0.53, blue: 0.31)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
            .shadow(color: Color(red: 1.0, green: 0.31, blue: 0.17).opacity(0.5), radius: 6)
    }
}

// MARK: - Counter strip

struct CounterStrip: View {
    @EnvironmentObject var store: BeatStore

    var body: some View {
        HStack(alignment: .center, spacing: 28) {
            VStack(alignment: .leading, spacing: 4) {
                Text("PRÓXIMO BEAT")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(2.2)
                    .foregroundStyle(.secondary)
                Text(store.total > 0 ? store.formattedNextNumber : "—")
                    .font(.system(size: 78, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .kerning(-2)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, Color(white: 0.6)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .lineLimit(1)
            }

            Divider().frame(height: 80)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 22) {
                    if let last = store.lastExistingNumber {
                        InfoPill(label: "último", value: String(format: "%03d", last))
                    }
                    InfoPill(label: "feitos", value: "\(store.doneCount)/\(store.total)")
                }
                Button {
                    store.copyNextNumberToClipboard()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 11))
                        Text("Copiar próximo número")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text("⌃⌥⌘N")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.25))
                            .cornerRadius(4)
                    }
                }
                .buttonStyle(AccentButtonStyle())
                .disabled(store.items.isEmpty)
            }

            Spacer()

            if let folder = store.folderURL {
                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                        Text(folder.lastPathComponent)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    ProgressView(value: store.progress)
                        .frame(width: 180)
                        .tint(Color(red: 0.18, green: 0.88, blue: 0.48))
                    Text("\(Int(store.progress * 100))% completo")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color.white.opacity(0.04), Color.clear],
                startPoint: .top, endPoint: .bottom
            )
        )
    }
}

struct InfoPill: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(.tertiary)
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
    }
}

// MARK: - Search bar

struct SearchBar: View {
    @EnvironmentObject var store: BeatStore
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
            TextField("Procurar por nome…", text: $store.filter)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
            if !store.filter.isEmpty {
                Button { store.filter = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.025))
    }
}

// MARK: - Footer bar

struct FooterBar: View {
    @EnvironmentObject var store: BeatStore
    var body: some View {
        HStack(spacing: 12) {
            Text("\(store.total) beats")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text("•").foregroundStyle(.tertiary)
            Text("\(store.doneCount) feitos")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer()
            Text("Clica nos cabeçalhos das colunas para ordenar")
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.15))
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.white.opacity(0.06)), alignment: .top)
    }
}

// MARK: - Button styles

struct AccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(LinearGradient(
                        colors: [Color(red: 1.0, green: 0.31, blue: 0.17),
                                 Color(red: 1.0, green: 0.45, blue: 0.25)],
                        startPoint: .top, endPoint: .bottom
                    ))
                    .opacity(configuration.isPressed ? 0.85 : 1)
            )
            .foregroundStyle(Color(red: 0.1, green: 0.04, blue: 0.02))
            .shadow(color: Color(red: 1.0, green: 0.31, blue: 0.17).opacity(0.3), radius: 6, y: 2)
    }
}
