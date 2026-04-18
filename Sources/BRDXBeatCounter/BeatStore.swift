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
}

@MainActor
final class BeatStore: ObservableObject {
    @Published var items: [BeatItem] = []
    @Published var activeIndex: Int = -1
    @Published var folderURL: URL?
    @Published var filter: String = ""

    private let defaults = UserDefaults.standard
    private let bookmarkKey = "brdx.folderBookmark"
    private let doneKey = "brdx.doneByFolder"
    private let activeKey = "brdx.activeByFolder"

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
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.title = "Escolher pasta de projetos"
        panel.prompt = "Abrir"
        if panel.runModal() == .OK, let url = panel.url {
            folderURL = url
            saveBookmark(url)
            rescan()
        }
    }

    func restoreLastFolder() {
        guard let data = defaults.data(forKey: bookmarkKey) else { return }
        var stale = false
        if let url = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale) {
            if url.startAccessingSecurityScopedResource() {
                folderURL = url
                rescan()
            }
        }
    }

    private func saveBookmark(_ url: URL) {
        if let data = try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil) {
            defaults.set(data, forKey: bookmarkKey)
        }
    }

    // MARK: - Scanning

    func rescan() {
        guard let folder = folderURL else { return }
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { return }

        var newItems: [BeatItem] = urls.map { url in
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            return BeatItem(
                name: url.lastPathComponent,
                url: url,
                number: Self.extractNumber(url.lastPathComponent),
                done: false,
                isDirectory: isDir
            )
        }

        newItems.sort { a, b in
            switch (a.number, b.number) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
        }

        // Restore done + active
        let doneStore = doneStoreForCurrent()
        for i in newItems.indices {
            if doneStore.contains(newItems[i].url.lastPathComponent) {
                newItems[i].done = true
            }
        }
        items = newItems

        if let savedName = activeByFolder()[folderKey()],
           let idx = items.firstIndex(where: { $0.url.lastPathComponent == savedName }) {
            activeIndex = idx
        } else if let firstUndone = items.firstIndex(where: { !$0.done }) {
            activeIndex = firstUndone
        } else if !items.isEmpty {
            activeIndex = 0
        } else {
            activeIndex = -1
        }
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
        persistDone()
    }

    func toggleDone(at idx: Int) {
        guard idx >= 0 && idx < items.count else { return }
        items[idx].done.toggle()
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
