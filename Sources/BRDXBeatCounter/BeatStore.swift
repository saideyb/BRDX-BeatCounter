import Foundation
import AppKit
import SwiftUI

struct BeatItem: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let url: URL
    let number: Int?
    var done: Bool = false
    var isDirectory: Bool
    var createdAt: Date?
    var modifiedAt: Date?

    /// Best-effort date to show in the list — prefer creation, fall back to modification.
    var displayDate: Date? { createdAt ?? modifiedAt }

    // Non-optional sortable proxies for SwiftUI Table's KeyPathComparator.
    var sortNumber: Int { number ?? Int.min }
    var sortDate: Date { displayDate ?? .distantPast }
    var sortDone: Int { done ? 1 : 0 }

    /// Numeric compact format: dd/mm/yy (no names, sortable when shown left-padded).
    var displayDateString: String {
        guard let d = displayDate else { return "" }
        return BeatItem.formatter.string(from: d)
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "dd/MM/yy"
        f.locale = Locale(identifier: "pt_PT")
        return f
    }()
}

enum BeatSort: String, CaseIterable, Identifiable {
    case numberDesc = "numero_desc"
    case numberAsc  = "numero_asc"
    case dateDesc   = "data_desc"
    case dateAsc    = "data_asc"
    case nameAsc    = "nome"

    var id: String { rawValue }
    var label: String {
        switch self {
        case .numberDesc: return "Nº — maior primeiro"
        case .numberAsc:  return "Nº — menor primeiro"
        case .dateDesc:   return "Data — mais recente"
        case .dateAsc:    return "Data — mais antigo"
        case .nameAsc:    return "Nome — A → Z"
        }
    }
}

@MainActor
final class BeatStore: ObservableObject {
    @Published var items: [BeatItem] = []
    @Published var activeIndex: Int = -1
    @Published var folderURL: URL?
    @Published var filter: String = ""
    @Published var sort: BeatSort = .numberDesc {
        didSet { if oldValue != sort { applySort(); defaults.set(sort.rawValue, forKey: sortKey) } }
    }

    private let defaults = UserDefaults.standard
    private let bookmarkKey = "brdx.folderBookmark"
    private let doneKey = "brdx.doneByFolder"
    private let activeKey = "brdx.activeByFolder"
    private let seenFoldersKey = "brdx.seenFolders"
    private let sortKey = "brdx.sort"

    private var folderMonitor: DispatchSourceFileSystemObject?
    private var folderMonitorFD: Int32 = -1
    private var rescanDebounce: DispatchWorkItem?

    init() {
        if let raw = defaults.string(forKey: sortKey), let s = BeatSort(rawValue: raw) {
            self.sort = s
        }
    }

    deinit {
        folderMonitor?.cancel()
    }

    // MARK: - Derived

    var total: Int { items.count }
    var doneCount: Int { items.filter { $0.done }.count }
    var remaining: Int { total - doneCount }
    var progress: Double { total == 0 ? 0 : Double(doneCount) / Double(total) }
    var activeItem: BeatItem? {
        guard activeIndex >= 0 && activeIndex < items.count else { return nil }
        return items[activeIndex]
    }

    /// Next number suggestion: highest existing numbered beat + 1, else 1
    var suggestedNextNumber: Int {
        let nums = items.compactMap { $0.number }
        return (nums.max() ?? 0) + 1
    }

    /// Highest existing numbered beat (the "último") or nil if none numbered.
    var lastExistingNumber: Int? {
        items.compactMap { $0.number }.max()
    }

    /// Zero-padded string of the next number. Padding matches the width used
    /// by existing files (e.g. "0116" → width 4; default 4).
    var formattedNextNumber: String {
        let width = max(4, String(lastExistingNumber ?? 0).count)
        return String(format: "%0\(width)d", suggestedNextNumber)
    }

    /// Number to display in the big counter: active item's number if present, else suggested next
    var displayNumber: Int? {
        if let n = activeItem?.number { return n }
        if total == 0 { return nil }
        return suggestedNextNumber
    }

    var filteredIndices: [Int] {
        guard !filter.isEmpty else { return Array(items.indices) }
        let q = filter.lowercased()
        return items.indices.filter { items[$0].name.lowercased().contains(q) }
    }

    // MARK: - Folder picking

    func pickFolder() {
        AppLog.info("pickFolder: opening NSOpenPanel")
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.title = "Escolher pasta de projetos"
        panel.prompt = "Abrir"
        if panel.runModal() == .OK, let url = panel.url {
            AppLog.info("pickFolder: selected \(url.path)")
            folderURL = url
            saveBookmark(url)
            rescan()
            startWatching(url)
        } else {
            AppLog.info("pickFolder: cancelled")
        }
    }

    func restoreLastFolder() {
        guard let data = defaults.data(forKey: bookmarkKey) else {
            AppLog.info("restoreLastFolder: no saved bookmark")
            return
        }
        var stale = false
        do {
            let url = try URL(resolvingBookmarkData: data, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale)
            if stale { AppLog.warn("restoreLastFolder: bookmark is stale") }
            if url.startAccessingSecurityScopedResource() {
                AppLog.info("restoreLastFolder: restored \(url.path)")
                folderURL = url
                rescan()
                startWatching(url)
            } else {
                AppLog.warn("restoreLastFolder: startAccessingSecurityScopedResource returned false for \(url.path)")
            }
        } catch {
            AppLog.error("restoreLastFolder: failed to resolve bookmark — \(error.localizedDescription)")
        }
    }

    private func saveBookmark(_ url: URL) {
        do {
            let data = try url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
            defaults.set(data, forKey: bookmarkKey)
            AppLog.info("saveBookmark: saved bookmark for \(url.path)")
        } catch {
            AppLog.error("saveBookmark: failed — \(error.localizedDescription)")
        }
    }

    // MARK: - Scanning

    func rescan() {
        guard let folder = folderURL else {
            AppLog.warn("rescan: no folderURL set")
            return
        }
        AppLog.info("rescan: scanning \(folder.path)")
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .creationDateKey, .contentModificationDateKey]
        let urls: [URL]
        do {
            urls = try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
        } catch {
            AppLog.error("rescan: contentsOfDirectory failed — \(error.localizedDescription)")
            return
        }

        var newItems: [BeatItem] = urls.map { url in
            let vals = try? url.resourceValues(forKeys: Set(keys))
            return BeatItem(
                name: url.lastPathComponent,
                url: url,
                number: Self.extractNumber(url.lastPathComponent),
                done: false,
                isDirectory: vals?.isDirectory ?? false,
                createdAt: vals?.creationDate,
                modifiedAt: vals?.contentModificationDate
            )
        }

        // First time we see this folder → everything that already exists counts as done.
        let key = folderKey()
        var seen = seenFolders()
        let isFirstScan = !seen.contains(key)
        if isFirstScan {
            for i in newItems.indices { newItems[i].done = true }
            seen.insert(key)
            defaults.set(Array(seen), forKey: seenFoldersKey)
            AppLog.info("rescan: first scan of this folder — marking all \(newItems.count) items as done")
        } else {
            let doneStore = doneStoreForCurrent()
            for i in newItems.indices {
                if doneStore.contains(newItems[i].url.lastPathComponent) {
                    newItems[i].done = true
                }
            }
        }
        items = newItems
        applySort()
        if isFirstScan { persistDone() }

        // Default: no active item → counter always shows "próximo beat" (max + 1) on launch.
        // User can click an item to inspect it during the session.
        activeIndex = -1
        let numbered = items.filter { $0.number != nil }.count
        AppLog.info("rescan: loaded \(items.count) items (\(numbered) numbered), activeIndex=\(activeIndex), done=\(items.filter{$0.done}.count)")
    }

    private func seenFolders() -> Set<String> {
        Set((defaults.array(forKey: seenFoldersKey) as? [String]) ?? [])
    }

    // MARK: - Folder watching

    /// Watches the chosen folder with a `DispatchSourceFileSystemObject` so new/edited
    /// files show up without the user having to hit "Recarregar". FL Studio and similar
    /// DAWs tend to write a temp file and rename it on save, which fires several events
    /// in quick succession — a short debounce coalesces them into a single rescan.
    private func startWatching(_ url: URL) {
        stopWatching()
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else {
            AppLog.warn("startWatching: open() failed for \(url.path) (errno=\(errno))")
            return
        }
        folderMonitorFD = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .rename, .delete, .attrib],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            self?.scheduleRescan()
        }
        source.setCancelHandler { [weak self] in
            guard let self else { return }
            if self.folderMonitorFD >= 0 {
                close(self.folderMonitorFD)
                self.folderMonitorFD = -1
            }
        }
        folderMonitor = source
        source.resume()
        AppLog.info("startWatching: monitoring \(url.path)")
    }

    private func stopWatching() {
        folderMonitor?.cancel()
        folderMonitor = nil
        rescanDebounce?.cancel()
        rescanDebounce = nil
    }

    private func scheduleRescan() {
        rescanDebounce?.cancel()
        let work = DispatchWorkItem { [weak self] in
            AppLog.info("scheduleRescan: folder changed — rescanning")
            self?.rescan()
        }
        rescanDebounce = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    /// Re-sort `items` in place according to the current `sort` mode.
    /// Unnumbered items are kept as a second group after numbered ones in number-based sorts.
    private func applySort() {
        let distantPast = Date.distantPast
        let distantFuture = Date.distantFuture
        switch sort {
        case .numberDesc:
            items.sort { a, b in
                switch (a.number, b.number) {
                case let (x?, y?): return x > y
                case (_?, nil): return true
                case (nil, _?): return false
                default: return a.name.localizedStandardCompare(b.name) == .orderedDescending
                }
            }
        case .numberAsc:
            items.sort { a, b in
                switch (a.number, b.number) {
                case let (x?, y?): return x < y
                case (_?, nil): return true
                case (nil, _?): return false
                default: return a.name.localizedStandardCompare(b.name) == .orderedAscending
                }
            }
        case .dateDesc:
            items.sort { ($0.displayDate ?? distantPast) > ($1.displayDate ?? distantPast) }
        case .dateAsc:
            items.sort { ($0.displayDate ?? distantFuture) < ($1.displayDate ?? distantFuture) }
        case .nameAsc:
            items.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    // MARK: - Bulk actions

    func markAllDone() {
        for i in items.indices { items[i].done = true }
        AppLog.info("markAllDone: \(items.count) items")
        persistDone()
    }

    func unmarkAllDone() {
        for i in items.indices { items[i].done = false }
        AppLog.info("unmarkAllDone: \(items.count) items")
        persistDone()
    }

    /// Copy the next beat number to the system pasteboard and show a toast.
    /// Designed to be called from a global hotkey while the user is in their DAW.
    func copyNextNumberToClipboard() {
        let text = formattedNextNumber
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        AppLog.info("copyNextNumberToClipboard: \(text)")
        Toast.show(title: "Próximo beat copiado", subtitle: text)
    }

    // MARK: - Number extraction

    static func extractNumber(_ name: String) -> Int? {
        let base = (name as NSString).deletingPathExtension
        // "beat 12", "beat_12", "beat-12", "beat12", "beat#12"
        if let m = base.range(of: #"(?i)beat[\s_\-#]*?(\d{1,4})"#, options: .regularExpression),
           let n = firstCaptureAsInt(in: String(base[m]), pattern: #"(?i)beat[\s_\-#]*?(\d{1,4})"#) {
            return n
        }
        // leading number "12 - foo", "012_foo"
        if let n = firstCaptureAsInt(in: base, pattern: #"^\s*(\d{1,4})\b"#) {
            return n
        }
        // "#12"
        if let n = firstCaptureAsInt(in: base, pattern: #"#\s*(\d{1,4})"#) {
            return n
        }
        return nil
    }

    private static func firstCaptureAsInt(in s: String, pattern: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(s.startIndex..., in: s)
        guard let match = regex.firstMatch(in: s, range: range),
              match.numberOfRanges >= 2,
              let r = Range(match.range(at: 1), in: s) else { return nil }
        return Int(s[r])
    }

    // MARK: - Actions

    func move(_ delta: Int) {
        guard !items.isEmpty else { return }
        activeIndex = max(0, min(items.count - 1, activeIndex + delta))
        persistActive()
    }

    func setActive(_ idx: Int) {
        guard idx >= 0 && idx < items.count else { return }
        activeIndex = idx
        persistActive()
    }

    func toggleDone() {
        guard activeIndex >= 0 && activeIndex < items.count else { return }
        items[activeIndex].done.toggle()
        AppLog.info("toggleDone: \(items[activeIndex].name) → done=\(items[activeIndex].done)")
        persistDone()
    }

    func toggleDone(at idx: Int) {
        guard idx >= 0 && idx < items.count else { return }
        items[idx].done.toggle()
        AppLog.info("toggleDone[\(idx)]: \(items[idx].name) → done=\(items[idx].done)")
        persistDone()
    }

    func jumpNextUndone() {
        guard !items.isEmpty else { return }
        if let next = (activeIndex+1..<items.count).first(where: { !items[$0].done }) {
            activeIndex = next; persistActive(); return
        }
        if let wrap = (0..<max(0, activeIndex)).first(where: { !items[$0].done }) {
            activeIndex = wrap; persistActive(); return
        }
        NSSound.beep()
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Open the project associated with a beat item. Handles three cases:
    ///  - item is itself an .flp (or other DAW) file → open it directly
    ///  - item is a folder → search shallow inside for an .flp and open it
    ///  - otherwise → open the item in its default handler
    func openProject(for item: BeatItem) {
        let ws = NSWorkspace.shared
        let daw: Set<String> = ["flp", "als", "logicx", "ptx", "rpp", "song", "cpr"]
        let ext = item.url.pathExtension.lowercased()

        if daw.contains(ext) {
            AppLog.info("openProject: opening DAW file \(item.url.path)")
            ws.open(item.url)
            return
        }

        if item.isDirectory {
            if let contents = try? FileManager.default.contentsOfDirectory(
                at: item.url, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]
            ) {
                // Prefer .flp, then any DAW ext, picking the most recently modified.
                let candidates = contents
                    .filter { daw.contains($0.pathExtension.lowercased()) }
                    .sorted { a, b in
                        let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                        let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                        return da > db
                    }
                if let flp = candidates.first(where: { $0.pathExtension.lowercased() == "flp" }) ?? candidates.first {
                    AppLog.info("openProject: opening \(flp.lastPathComponent) inside \(item.name)")
                    ws.open(flp)
                    return
                }
            }
            AppLog.info("openProject: no DAW project inside \(item.name), opening folder")
            ws.open(item.url)
            return
        }

        AppLog.info("openProject: opening \(item.url.path) with default handler")
        ws.open(item.url)
    }

    // MARK: - Persistence helpers

    private func folderKey() -> String { folderURL?.path ?? "none" }

    private func doneByFolder() -> [String: [String]] {
        (defaults.dictionary(forKey: doneKey) as? [String: [String]]) ?? [:]
    }
    private func activeByFolder() -> [String: String] {
        (defaults.dictionary(forKey: activeKey) as? [String: String]) ?? [:]
    }

    private func doneStoreForCurrent() -> Set<String> {
        Set(doneByFolder()[folderKey()] ?? [])
    }

    private func persistDone() {
        var all = doneByFolder()
        all[folderKey()] = items.filter { $0.done }.map { $0.url.lastPathComponent }
        defaults.set(all, forKey: doneKey)
    }

    private func persistActive() {
        var all = activeByFolder()
        if let name = activeItem?.url.lastPathComponent {
            all[folderKey()] = name
        }
        defaults.set(all, forKey: activeKey)
    }
}
