import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var store: BeatStore

    var body: some View {
        HStack(spacing: 0) {
            CounterPane()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            SidebarPane()
                .frame(width: 360)
        }
        .background(Color(red: 0.04, green: 0.04, blue: 0.045))
        .preferredColorScheme(.dark)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 8) {
                    LogoView().frame(width: 18, height: 18)
                    Text("BRDX").fontWeight(.bold)
                    Text("BeatCounter").foregroundStyle(.secondary)
                }
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button { store.pickFolder() } label: {
                    Label("Abrir Pasta", systemImage: "folder")
                }
                .help("Escolher pasta de projetos (⌘O)")

                Button { store.toggleDone() } label: {
                    Label("Marcar", systemImage: "checkmark.circle")
                }
                .help("Marcar beat atual (⏎)")
                .disabled(store.activeItem == nil)

                Button { store.markAllDone() } label: {
                    Label("Todos", systemImage: "checkmark.circle.fill")
                }
                .help("Marcar todos como feitos (⌘⇧D)")
                .disabled(store.items.isEmpty)
            }
        }
    }
}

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

// MARK: - Counter Pane

struct CounterPane: View {
    @EnvironmentObject var store: BeatStore
    @State private var pulse: Bool = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Text(statusLabel)
                .font(.system(size: 11, weight: .semibold))
                .tracking(3)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            Text(displayText)
                .font(.system(size: 220, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .kerning(-6)
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, Color(white: 0.55)],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .scaleEffect(pulse ? 1.03 : 1.0)
                .animation(.spring(response: 0.22, dampingFraction: 0.6), value: pulse)
                .onChange(of: store.activeIndex) { _, _ in
                    pulse = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { pulse = false }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            HStack(spacing: 22) {
                if let last = store.lastExistingNumber {
                    StatChip(label: "último", value: String(format: "%03d", last))
                }
                StatChip(label: "próximo", value: store.formattedNextNumber, highlight: true)
                StatChip(label: "feitos", value: "\(store.doneCount)/\(store.total)")
            }

            Button {
                store.copyNextNumberToClipboard()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.clipboard")
                    Text("Copiar próximo  ")
                    Text(store.formattedNextNumber)
                        .fontWeight(.bold).monospacedDigit()
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .help("Copia o próximo número para a clipboard. Atalho global: ⌃⌥⌘N")

            HStack(spacing: 10) {
                Button { store.move(-1) } label: {
                    Label("Anterior", systemImage: "arrow.left")
                }
                .buttonStyle(GhostButtonStyle())

                Button { store.move(1) } label: {
                    Label("Próximo", systemImage: "arrow.right")
                }
                .buttonStyle(GhostButtonStyle())

                Button { store.jumpNextUndone() } label: {
                    Label("Próximo livre", systemImage: "forward.end")
                }
                .buttonStyle(GhostButtonStyle())
            }
            .padding(.top, 8)

            Spacer()

            if let folder = store.folderURL {
                HStack(spacing: 10) {
                    Image(systemName: "folder.fill").foregroundStyle(.tertiary)
                    Text(folder.lastPathComponent)
                        .foregroundStyle(.secondary)
                        .font(.system(size: 12))
                    Spacer().frame(width: 8)
                    ProgressView(value: store.progress)
                        .frame(width: 160)
                        .tint(Color(red: 0.18, green: 0.88, blue: 0.48))
                    Text("\(Int(store.progress * 100))%")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.03))
                .cornerRadius(10)
                .padding(.bottom, 14)
            } else {
                VStack(spacing: 8) {
                    Text("Nenhuma pasta carregada")
                        .font(.system(size: 13, weight: .semibold))
                    Text("⌘O para escolher a pasta de projetos")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 14)
            }
        }
        .padding(24)
    }

    private var displayText: String {
        if let n = store.displayNumber { return String(format: "%03d", n) }
        return "—"
    }

    private var statusLabel: String {
        guard let item = store.activeItem else {
            return store.total == 0 ? "primeiro beat" : "próximo beat a fazer"
        }
        return item.done ? "beat concluído" : "beat atual"
    }
}

struct StatChip: View {
    let label: String
    let value: String
    var highlight: Bool = false
    var body: some View {
        HStack(spacing: 6) {
            Text(label).foregroundStyle(.secondary)
            Text(value)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(highlight ? Color(red: 1.0, green: 0.31, blue: 0.17) : .primary)
        }
        .font(.system(size: 13))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(LinearGradient(
                        colors: [Color(red: 1.0, green: 0.31, blue: 0.17),
                                 Color(red: 1.0, green: 0.45, blue: 0.25)],
                        startPoint: .top, endPoint: .bottom
                    ))
                    .opacity(configuration.isPressed ? 0.85 : 1)
            )
            .foregroundStyle(Color(red: 0.1, green: 0.04, blue: 0.02))
            .shadow(color: Color(red: 1.0, green: 0.31, blue: 0.17).opacity(0.3), radius: 8, y: 2)
    }
}

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.10 : 0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .foregroundStyle(.primary)
    }
}

// MARK: - Sidebar

struct SidebarPane: View {
    @EnvironmentObject var store: BeatStore

    private var sortShortLabel: String {
        switch store.sort {
        case .numberDesc: return "Nº ↓"
        case .numberAsc:  return "Nº ↑"
        case .dateDesc:   return "Data ↓"
        case .dateAsc:    return "Data ↑"
        case .nameAsc:    return "A–Z"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("BEATS")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(2)
                    .foregroundStyle(.secondary)
                Spacer()
                Menu {
                    ForEach(BeatSort.allCases) { option in
                        Button {
                            store.sort = option
                        } label: {
                            if store.sort == option {
                                Label(option.label, systemImage: "checkmark")
                            } else {
                                Text(option.label)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 10))
                        Text(sortShortLabel)
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Ordenar lista")

                Button { store.rescan() } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .help("Recarregar (⌘R)")
                .padding(.leading, 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            Divider()

            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.tertiary)
                    .font(.system(size: 12))
                TextField("Procurar…", text: $store.filter)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Color.white.opacity(0.04))
            .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.white.opacity(0.06)), alignment: .bottom)

            if store.items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 28))
                        .foregroundStyle(.tertiary)
                    Text("Sem beats")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Escolhe a pasta com ⌘O")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(store.filteredIndices, id: \.self) { idx in
                                BeatRow(idx: idx)
                                    .id(idx)
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: store.activeIndex) { _, new in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            proxy.scrollTo(new, anchor: .center)
                        }
                    }
                }
            }
        }
        .background(Color(red: 0.07, green: 0.07, blue: 0.08))
    }
}

struct BeatRow: View {
    @EnvironmentObject var store: BeatStore
    let idx: Int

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

    var body: some View {
        let item = store.items[idx]
        let isActive = idx == store.activeIndex
        let isLatest = item.number != nil && item.number == store.lastExistingNumber

        HStack(spacing: 10) {
            Text(item.number != nil ? String(format: "%03d", item.number!) : "·")
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(isLatest ? Color(red: 1.0, green: 0.31, blue: 0.17) : (isActive ? Color(red: 1.0, green: 0.31, blue: 0.17) : .secondary))
                .frame(width: 38, alignment: .trailing)

            Image(systemName: item.isDirectory ? "folder.fill" : "doc")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)

            Text(item.name)
                .font(.system(size: 12.5))
                .foregroundStyle(item.done ? Color.secondary : Color.primary)
                .strikethrough(item.done)
                .lineLimit(1)
                .truncationMode(.middle)

            if !item.displayDateString.isEmpty {
                Text(item.displayDateString)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .help(fullDate(for: item))
            }

            if isLatest {
                Text("ÚLTIMO")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color(red: 1.0, green: 0.31, blue: 0.17).opacity(0.18))
                    .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.25))
                    .cornerRadius(3)
            }

            Spacer(minLength: 4)

            Button {
                store.toggleDone(at: idx)
            } label: {
                ZStack {
                    Circle()
                        .fill(item.done ? Color(red: 0.18, green: 0.88, blue: 0.48) : Color.clear)
                    Circle()
                        .stroke(item.done ? Color.clear : Color.white.opacity(0.15), lineWidth: 1.5)
                    if item.done {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Color(red: 0.03, green: 0.16, blue: 0.08))
                    }
                }
                .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(isActive ? Color(red: 1.0, green: 0.31, blue: 0.17).opacity(0.14) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(isActive ? Color(red: 1.0, green: 0.31, blue: 0.17).opacity(0.7) : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { store.setActive(idx) }
        .contextMenu {
            Button("Mostrar no Finder") { store.revealInFinder(item.url) }
            Button(item.done ? "Desmarcar" : "Marcar como feito") { store.toggleDone(at: idx) }
        }
    }
}
