import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Root view

struct RecordingsView: View {
    @EnvironmentObject var store: RecordingStore
    @ObservedObject private var player = AudioPlayer.shared

    @State private var filter: String = ""
    @State private var newFolderPresented = false
    @State private var newFolderName = ""

    var body: some View {
        Group {
            if store.rootURL == nil {
                emptyState
            } else {
                HStack(spacing: 0) {
                    sidebar.frame(minWidth: 220, idealWidth: 240, maxWidth: 260)
                    Divider()
                    main
                }
            }
        }
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "waveform.path")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.tertiary)
            Text("Escolhe a pasta das tuas gravações")
                .font(.system(size: 15, weight: .semibold))
            Text("Organiza demos, takes e músicas em progresso em sub-pastas. Dá pra marcar estado (rascunho / WIP / acabado) e tocar diretamente daqui.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            Button("Escolher pasta…") { store.pickRoot() }
                .buttonStyle(AccentButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            HStack {
                Text("PASTAS")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    newFolderName = ""
                    newFolderPresented = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Nova pasta")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Divider()

            ScrollView {
                VStack(spacing: 1) {
                    // root
                    folderRow(
                        name: store.rootURL?.lastPathComponent ?? "—",
                        icon: "tray.fill",
                        isSelected: store.currentFolderURL == store.rootURL,
                        isRoot: true
                    )
                    .onTapGesture {
                        store.currentFolderURL = store.rootURL
                        store.rescan()
                    }
                    .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                        if let root = store.rootURL {
                            handleDrop(providers, to: root)
                            return true
                        }
                        return false
                    }

                    // subfolders
                    ForEach(store.folders) { f in
                        folderRow(
                            name: "\(f.name)  (\(f.fileCount))",
                            icon: "folder.fill",
                            isSelected: store.currentFolderURL == f.url,
                            isRoot: false
                        )
                        .onTapGesture {
                            store.currentFolderURL = f.url
                            store.rescan()
                        }
                        .contextMenu {
                            Button("Renomear…") { promptRenameFolder(f) }
                            Button("Mostrar no Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting([f.url])
                            }
                            Divider()
                            Button("Mover para Trash", role: .destructive) { store.deleteFolder(f) }
                        }
                        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                            handleDrop(providers, to: f.url)
                            return true
                        }
                    }
                }
                .padding(.top, 4)
            }

            Spacer(minLength: 0)

            // footer — status summary
            let c = statusCounts()
            HStack(spacing: 12) {
                statusBadge(.acabado, count: c.acabado)
                statusBadge(.wip,     count: c.wip)
                statusBadge(.rascunho, count: c.rascunho)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color.black.opacity(0.2))
            .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.white.opacity(0.06)), alignment: .top)
        }
        .sheet(isPresented: $newFolderPresented) { newFolderSheet }
    }

    private func folderRow(name: String, icon: String, isSelected: Bool, isRoot: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundStyle(isSelected
                    ? Color(red: 1.0, green: 0.45, blue: 0.25)
                    : Color.white.opacity(0.35))
            Text(name)
                .font(.system(size: 12, weight: isRoot ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.7))
                .lineLimit(1).truncationMode(.middle)
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .contentShape(Rectangle())
        .background(
            Rectangle().fill(isSelected ? Color.white.opacity(0.07) : Color.clear)
        )
    }

    // MARK: Main content

    private var main: some View {
        VStack(spacing: 0) {
            // top bar: search + count + "import"
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                TextField("Procurar…", text: $filter)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                if !filter.isEmpty {
                    Button { filter = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()

                if player.playingURL != nil {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform")
                            .font(.system(size: 10))
                            .foregroundStyle(.orange)
                            .symbolEffect(.variableColor.iterative, options: .repeating, isActive: true)
                        Text("A tocar")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Button { AudioPlayer.shared.stop() } label: {
                            Image(systemName: "stop.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.trailing, 4)
                }

                Text("\(filtered.count) ficheiros")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Color.white.opacity(0.025))

            Divider()

            if store.recordings.isEmpty {
                importHint
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(filtered) { rec in
                            RecordingCard(rec: rec)
                                .onDrag {
                                    NSItemProvider(object: rec.url as NSURL)
                                }
                        }
                    }
                    .padding(12)
                }
            }
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            let target = store.currentFolderURL ?? store.rootURL
            if let target {
                handleDrop(providers, to: target)
                return true
            }
            return false
        }
    }

    private var importHint: some View {
        VStack(spacing: 10) {
            Image(systemName: "arrow.down.circle")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.tertiary)
            Text("Arrasta ficheiros áudio para esta zona")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            Text("mp3 · wav · m4a · aiff · flac · opus")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
    }

    private var filtered: [Recording] {
        filter.isEmpty
            ? store.recordings
            : store.recordings.filter { $0.name.localizedCaseInsensitiveContains(filter) }
    }

    // MARK: Drop handling

    private func handleDrop(_ providers: [NSItemProvider], to target: URL) {
        var collected: [URL] = []
        let group = DispatchGroup()
        for p in providers {
            group.enter()
            _ = p.loadObject(ofClass: URL.self) { url, _ in
                if let url { collected.append(url) }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            guard let root = store.rootURL else { return }
            let fm = FileManager.default
            var didSomething = false
            for u in collected {
                let isInsideRoot = u.path.hasPrefix(root.path + "/") || u.path == root.path
                let dstCandidate = target.appendingPathComponent(u.lastPathComponent)
                // Skip drop onto self-parent
                if dstCandidate.path == u.path { continue }

                let finalURL = fm.fileExists(atPath: dstCandidate.path)
                    ? RecordingStore.uniqueURL(base: dstCandidate)
                    : dstCandidate
                do {
                    if isInsideRoot {
                        try fm.moveItem(at: u, to: finalURL)
                    } else if RecordingStore.isAudio(u) {
                        try fm.copyItem(at: u, to: finalURL)
                    } else {
                        continue
                    }
                    didSomething = true
                } catch {
                    AppLog.error("rec.drop: \(error.localizedDescription)")
                }
            }
            if didSomething { store.rescan() }
        }
    }

    // MARK: Status footer

    private func statusCounts() -> (rascunho: Int, wip: Int, acabado: Int) {
        var r = 0, w = 0, a = 0
        for rec in store.recordings {
            switch rec.status {
            case .rascunho: r += 1
            case .wip:      w += 1
            case .acabado:  a += 1
            }
        }
        return (r, w, a)
    }

    private func statusBadge(_ s: RecordingStatus, count: Int) -> some View {
        HStack(spacing: 5) {
            Circle().fill(Color(nsColor: s.color)).frame(width: 7, height: 7)
            Text("\(count)")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Prompts

    private var newFolderSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Nova pasta")
                .font(.system(size: 13, weight: .semibold))
            TextField("ex: demos, finished, collab-tiago", text: $newFolderName)
                .textFieldStyle(.roundedBorder)
                .onSubmit(commitNewFolder)
                .frame(width: 300)
            HStack {
                Spacer()
                Button("Cancelar") { newFolderPresented = false }
                Button("Criar") { commitNewFolder() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(newFolderName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
    }

    private func commitNewFolder() {
        let name = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        if store.createFolder(name: name) {
            newFolderPresented = false
        }
    }

    private func promptRenameFolder(_ f: RecFolder) {
        let alert = NSAlert()
        alert.messageText = "Renomear pasta"
        alert.informativeText = "Novo nome:"
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancelar")
        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        input.stringValue = f.name
        alert.accessoryView = input
        alert.window.initialFirstResponder = input
        if alert.runModal() == .alertFirstButtonReturn {
            store.renameFolder(f, to: input.stringValue)
        }
    }
}

// MARK: - Card

struct RecordingCard: View {
    let rec: Recording
    @EnvironmentObject var store: RecordingStore
    @ObservedObject private var player = AudioPlayer.shared
    @State private var editingName = false
    @State private var nameBuf = ""

    private var isPlaying: Bool { player.playingURL == rec.url }
    private var accent: NSColor { rec.status.color }

    var body: some View {
        HStack(spacing: 12) {
            // Play button — doubles as status-colored disc
            Button {
                player.toggle(rec.url)
            } label: {
                ZStack {
                    Circle().fill(Color(nsColor: accent))
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(x: isPlaying ? 0 : 1)
                }
                .frame(width: 34, height: 34)
                .shadow(color: Color(nsColor: accent).opacity(isPlaying ? 0.45 : 0), radius: 8)
            }
            .buttonStyle(.plain)

            // Name + meta
            VStack(alignment: .leading, spacing: 4) {
                if editingName {
                    TextField("", text: $nameBuf)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, weight: .semibold))
                        .onSubmit { commitRename() }
                        .onExitCommand { editingName = false }
                } else {
                    Text(rec.name)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1).truncationMode(.middle)
                        .onTapGesture(count: 2) { startRename() }
                }
                HStack(spacing: 10) {
                    Text(rec.displaySize)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.tertiary)
                    Text(rec.displayDate)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            // Progress bar while playing
            if isPlaying {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.white.opacity(0.06))
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(nsColor: accent))
                            .frame(width: geo.size.width * player.progress)
                    }
                }
                .frame(width: 120, height: 4)
            }

            // Status pill
            StatusPill(status: rec.status) { newStatus in
                store.setStatus(rec, to: newStatus)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isPlaying ? Color.white.opacity(0.06) : Color.white.opacity(0.025))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isPlaying ? Color(nsColor: accent).opacity(0.45) : Color.white.opacity(0.06), lineWidth: 1)
        )
        .contextMenu {
            Button("Renomear") { startRename() }
            Menu("Mover para…") {
                if let root = store.rootURL, store.currentFolderURL != root {
                    Button("↑ Pasta raiz") { store.moveFile(rec, toFolder: root) }
                    Divider()
                }
                ForEach(store.folders) { f in
                    if f.url != store.currentFolderURL {
                        Button(f.name) { store.moveFile(rec, toFolder: f.url) }
                    }
                }
            }
            Divider()
            Menu("Estado") {
                ForEach(RecordingStatus.allCases, id: \.self) { s in
                    Button {
                        store.setStatus(rec, to: s)
                    } label: {
                        HStack {
                            if s == rec.status { Image(systemName: "checkmark") }
                            Text(s.label)
                        }
                    }
                }
            }
            Divider()
            Button("Mostrar no Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([rec.url])
            }
            Button("Mover para Trash", role: .destructive) { store.trashFile(rec) }
        }
    }

    private func startRename() {
        nameBuf = rec.name
        editingName = true
    }

    private func commitRename() {
        let trimmed = nameBuf.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && trimmed != rec.name {
            store.renameFile(rec, to: trimmed)
        }
        editingName = false
    }
}

// MARK: - Status pill

struct StatusPill: View {
    let status: RecordingStatus
    let onChange: (RecordingStatus) -> Void

    var body: some View {
        Menu {
            ForEach(RecordingStatus.allCases, id: \.self) { s in
                Button {
                    onChange(s)
                } label: {
                    HStack {
                        if s == status { Image(systemName: "checkmark") }
                        Circle().fill(Color(nsColor: s.color)).frame(width: 8, height: 8)
                        Text(s.label)
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Circle().fill(Color(nsColor: status.color)).frame(width: 6, height: 6)
                Text(status.label)
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(Color(nsColor: status.color))
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(nsColor: status.color).opacity(0.14))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color(nsColor: status.color).opacity(0.3), lineWidth: 0.5)
            )
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}
