import SwiftUI
import AppKit

/// Compact view shown inside the menu-bar popover. Designed to be scanned
/// at a glance while the DAW is focused.
struct MenuBarPopoverView: View {
    @EnvironmentObject var store: BeatStore
    @EnvironmentObject var prefs: Preferences
    @Environment(\.openWindow) var openWindow

    private var recentBeats: [BeatItem] {
        let numbered = store.items.filter { $0.number != nil }
        return Array(numbered.sorted { ($0.number ?? 0) > ($1.number ?? 0) }.prefix(10))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            recentSection
            Divider()
            footer
        }
        .frame(width: 320)
        .background(Color(red: 0.08, green: 0.08, blue: 0.09))
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "metronome.fill")
                        .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.25))
                    Text("BRDX BeatCounter")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                Spacer()
                if store.folderURL != nil {
                    Button { store.rescan() } label: {
                        Image(systemName: "arrow.clockwise").font(.system(size: 10))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }

            VStack(spacing: 2) {
                Text("PRÓXIMO BEAT")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(2)
                    .foregroundStyle(.tertiary)
                Text(store.total > 0 ? store.formattedNextNumber : "—")
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(
                        LinearGradient(colors: [.white, Color(white: 0.55)], startPoint: .top, endPoint: .bottom)
                    )
            }

            HStack(spacing: 8) {
                if let last = store.lastExistingNumber {
                    StatMiniPill(label: "último", value: String(format: "%03d", last))
                }
                StatMiniPill(label: "feitos", value: "\(store.doneCount)/\(store.total)")
            }

            Button {
                store.copyNextNumberToClipboard()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.clipboard").font(.system(size: 10))
                    Text("Copiar  \(store.formattedNextNumber)")
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                    Text("⌃⌥⌘N")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Color.black.opacity(0.25))
                        .cornerRadius(3)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(AccentButtonStyle())
            .disabled(store.items.isEmpty)
        }
        .padding(14)
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("ÚLTIMOS 10")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(2)
                    .foregroundStyle(.tertiary)
                Spacer()
                Text("duplo-clique abre .flp")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)

            if recentBeats.isEmpty {
                Text(store.folderURL == nil ? "Sem pasta. Abre em ⌘O." : "Sem beats numerados")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 18)
            } else {
                VStack(spacing: 1) {
                    ForEach(recentBeats) { item in
                        RecentBeatRow(item: item)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first(where: { $0.title.contains("BRDX") })?.makeKeyAndOrderFront(nil)
                if NSApp.windows.first(where: { $0.title.contains("BRDX") }) == nil {
                    openWindow(id: "main")
                }
            } label: {
                Label("Abrir app", systemImage: "macwindow")
                    .font(.system(size: 11))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            Spacer()

            Menu {
                Toggle("Mostrar número na menu bar", isOn: $prefs.menuBarShowNumber)
                Divider()
                Toggle("Ícone na Dock", isOn: $prefs.showDockIcon)
                Toggle("Ícone na menu bar", isOn: $prefs.showMenuBarItem)
                Divider()
                Button("Sair") { NSApp.terminate(nil) }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 11))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color.black.opacity(0.25))
    }
}

private struct StatMiniPill: View {
    let label: String
    let value: String
    var body: some View {
        VStack(spacing: 1) {
            Text(label.uppercased())
                .font(.system(size: 8, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(.tertiary)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.04))
        .cornerRadius(6)
    }
}

private struct RecentBeatRow: View {
    @EnvironmentObject var store: BeatStore
    let item: BeatItem

    var body: some View {
        HStack(spacing: 8) {
            Text(item.number.map { String(format: "%03d", $0) } ?? "—")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.25))
                .frame(width: 34, alignment: .trailing)

            Image(systemName: item.isDirectory ? "folder.fill" : "doc")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)

            Text(item.name)
                .font(.system(size: 11.5))
                .strikethrough(item.done)
                .foregroundStyle(item.done ? .secondary : .primary)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 4)

            Text(item.displayDateString)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.02))
        .cornerRadius(5)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            store.openProject(for: item)
        }
        .contextMenu {
            Button("Abrir ficheiro") { store.openProject(for: item) }
            Button("Mostrar no Finder") { store.revealInFinder(item.url) }
            Divider()
            Button(item.done ? "Desmarcar" : "Marcar como feito") {
                if let idx = store.items.firstIndex(where: { $0.id == item.id }) {
                    store.toggleDone(at: idx)
                }
            }
        }
        .help("Duplo-clique para abrir o projeto em FL Studio")
    }
}
