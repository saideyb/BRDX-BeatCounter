import Foundation
import AppKit
import AVFoundation
import SwiftUI

// MARK: - Status

enum RecordingStatus: String, CaseIterable, Codable {
    case rascunho  // draft / unfinished
    case wip       // work-in-progress / medio
    case acabado   // finished

    var label: String {
        switch self {
        case .rascunho: return "RASCUNHO"
        case .wip:      return "WIP"
        case .acabado:  return "ACABADO"
        }
    }

    /// Returns an NSColor; SwiftUI sites wrap with `Color(nsColor:)`.
    var color: NSColor {
        switch self {
        case .rascunho: return NSColor(calibratedRed: 0.45, green: 0.48, blue: 0.52, alpha: 1)
        case .wip:      return NSColor(calibratedRed: 0.98, green: 0.64, blue: 0.06, alpha: 1)
        case .acabado:  return NSColor(calibratedRed: 0.18, green: 0.78, blue: 0.42, alpha: 1)
        }
    }

    /// Next step in the natural progression.
    var cycled: RecordingStatus {
        switch self {
        case .rascunho: return .wip
        case .wip:      return .acabado
        case .acabado:  return .rascunho
        }
    }
}

// MARK: - Models

struct RecFolder: Identifiable, Hashable {
    var id: URL { url }
    let name: String
    let url: URL
    let fileCount: Int
}

struct Recording: Identifiable, Hashable {
    var id: URL { url }
    let name: String
    let url: URL
    let size: Int64
    let modifiedAt: Date
    var status: RecordingStatus

    var displaySize: String {
        let f = ByteCountFormatter(); f.countStyle = .file
        return f.string(fromByteCount: size)
    }

    static let dateFmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "dd/MM/yy"
        f.locale = Locale(identifier: "pt_PT"); return f
    }()
    var displayDate: String { Self.dateFmt.string(from: modifiedAt) }
}

// MARK: - Store

@MainActor
final class RecordingStore: ObservableObject {
    @Published var rootURL: URL?
    @Published var currentFolderURL: URL?
    @Published var folders: [RecFolder] = []
    @Published var recordings: [Recording] = []

    private let defaults = UserDefaults.standard
    private let bookmarkKey = "brdx.rec.rootBookmark"
    private let statusKey   = "brdx.rec.statusByPath"

    private var monitor: DispatchSourceFileSystemObject?
    private var monitorFD: Int32 = -1
    private var rescanDebounce: DispatchWorkItem?

    /// Audio extensions we surface in the Recordings list.
    static let audioExts: Set<String> = ["mp3", "wav", "m4a", "aac", "flac", "aiff", "aif", "ogg", "opus"]

    deinit { monitor?.cancel() }

    // MARK: Pick / restore root

    func pickRoot() {
        AppLog.info("rec.pickRoot: opening NSOpenPanel")
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.title = "Escolher pasta de gravações"
        panel.prompt = "Escolher"
        if panel.runModal() == .OK, let url = panel.url {
            rootURL = url
            currentFolderURL = url
            saveBookmark(url)
            rescan()
            startWatching(url)
        }
    }

    func restoreLast() {
        guard let data = defaults.data(forKey: bookmarkKey) else { return }
        var stale = false
        do {
            let url = try URL(resolvingBookmarkData: data,
                              options: [.withSecurityScope],
                              relativeTo: nil,
                              bookmarkDataIsStale: &stale)
            if url.startAccessingSecurityScopedResource() {
                rootURL = url
                currentFolderURL = url
                rescan()
                startWatching(url)
                AppLog.info("rec.restoreLast: restored \(url.path)")
            }
        } catch {
            AppLog.error("rec.restoreLast: \(error.localizedDescription)")
        }
    }

    private func saveBookmark(_ url: URL) {
        if let data = try? url.bookmarkData(options: [.withSecurityScope],
                                             includingResourceValuesForKeys: nil,
                                             relativeTo: nil) {
            defaults.set(data, forKey: bookmarkKey)
        }
    }

    // MARK: Scan

    func rescan() {
        guard let root = rootURL else { return }
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey]

        // Sidebar: immediate subfolders of root.
        let rootContents = (try? fm.contentsOfDirectory(at: root,
                                                         includingPropertiesForKeys: keys,
                                                         options: [.skipsHiddenFiles])) ?? []
        folders = rootContents
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
            .map { url in
                let sub = (try? fm.contentsOfDirectory(at: url,
                                                        includingPropertiesForKeys: [.isDirectoryKey],
                                                        options: [.skipsHiddenFiles])) ?? []
                let count = sub.filter { Self.isAudio($0) }.count
                return RecFolder(name: url.lastPathComponent, url: url, fileCount: count)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        // Main: audio files in the selected folder.
        let current = currentFolderURL ?? root
        let contents = (try? fm.contentsOfDirectory(at: current,
                                                     includingPropertiesForKeys: keys,
                                                     options: [.skipsHiddenFiles])) ?? []
        let statusMap = loadStatusMap()

        recordings = contents.compactMap { url -> Recording? in
            guard Self.isAudio(url) else { return nil }
            let vals = try? url.resourceValues(forKeys: Set(keys))
            return Recording(
                name: url.lastPathComponent,
                url: url,
                size: Int64(vals?.fileSize ?? 0),
                modifiedAt: vals?.contentModificationDate ?? .distantPast,
                status: statusMap[url.path] ?? .rascunho
            )
        }
        .sorted { $0.modifiedAt > $1.modifiedAt }

        AppLog.info("rec.rescan: \(folders.count) folders, \(recordings.count) files in \(current.lastPathComponent)")
    }

    static func isAudio(_ url: URL) -> Bool {
        audioExts.contains(url.pathExtension.lowercased())
    }

    // MARK: Folder ops

    @discardableResult
    func createFolder(name: String) -> Bool {
        guard let root = rootURL else { return false }
        let clean = Self.sanitize(name)
        guard !clean.isEmpty else { return false }
        let url = root.appendingPathComponent(clean, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
            rescan()
            return true
        } catch {
            AppLog.error("rec.createFolder: \(error.localizedDescription)")
            NSSound.beep()
            return false
        }
    }

    func renameFolder(_ folder: RecFolder, to newName: String) {
        let clean = Self.sanitize(newName)
        guard !clean.isEmpty, clean != folder.name else { return }
        let newURL = folder.url.deletingLastPathComponent().appendingPathComponent(clean, isDirectory: true)
        do {
            try FileManager.default.moveItem(at: folder.url, to: newURL)
            if currentFolderURL?.path == folder.url.path { currentFolderURL = newURL }
            rescan()
        } catch {
            AppLog.error("rec.renameFolder: \(error.localizedDescription)")
            NSSound.beep()
        }
    }

    func deleteFolder(_ folder: RecFolder) {
        do {
            try FileManager.default.trashItem(at: folder.url, resultingItemURL: nil)
            if currentFolderURL?.path == folder.url.path { currentFolderURL = rootURL }
            rescan()
        } catch {
            AppLog.error("rec.deleteFolder: \(error.localizedDescription)")
        }
    }

    // MARK: File ops

    func renameFile(_ rec: Recording, to newName: String) {
        let ext = rec.url.pathExtension
        let clean = Self.sanitize(newName, preserveExt: ext)
        guard !clean.isEmpty, clean != rec.name else { return }
        let newURL = rec.url.deletingLastPathComponent().appendingPathComponent(clean)
        do {
            try FileManager.default.moveItem(at: rec.url, to: newURL)
            migrateStatusKey(from: rec.url.path, to: newURL.path)
            rescan()
        } catch {
            AppLog.error("rec.renameFile: \(error.localizedDescription)")
            NSSound.beep()
        }
    }

    func moveFile(_ rec: Recording, toFolder folderURL: URL) {
        let newURL = folderURL.appendingPathComponent(rec.url.lastPathComponent)
        guard newURL != rec.url else { return }
        do {
            try FileManager.default.moveItem(at: rec.url, to: newURL)
            migrateStatusKey(from: rec.url.path, to: newURL.path)
            rescan()
        } catch {
            AppLog.error("rec.moveFile: \(error.localizedDescription)")
            NSSound.beep()
        }
    }

    func trashFile(_ rec: Recording) {
        do {
            try FileManager.default.trashItem(at: rec.url, resultingItemURL: nil)
            var map = loadStatusMap()
            map.removeValue(forKey: rec.url.path)
            saveStatusMap(map)
            rescan()
        } catch {
            AppLog.error("rec.trashFile: \(error.localizedDescription)")
        }
    }

    /// Import files from the Finder (or anywhere outside the root). Always copy — never move.
    func importFiles(_ urls: [URL], to target: URL? = nil) {
        let dst = target ?? currentFolderURL ?? rootURL
        guard let dst else { return }
        let fm = FileManager.default
        for src in urls where Self.isAudio(src) {
            let candidate = dst.appendingPathComponent(src.lastPathComponent)
            let final = fm.fileExists(atPath: candidate.path)
                ? Self.uniqueURL(base: candidate)
                : candidate
            try? fm.copyItem(at: src, to: final)
        }
        rescan()
    }

    // MARK: Status

    func setStatus(_ rec: Recording, to status: RecordingStatus) {
        var map = loadStatusMap()
        map[rec.url.path] = status
        saveStatusMap(map)
        if let idx = recordings.firstIndex(where: { $0.id == rec.id }) {
            recordings[idx].status = status
        }
    }

    private func loadStatusMap() -> [String: RecordingStatus] {
        guard let raw = defaults.dictionary(forKey: statusKey) as? [String: String] else { return [:] }
        var out: [String: RecordingStatus] = [:]
        for (k, v) in raw { if let s = RecordingStatus(rawValue: v) { out[k] = s } }
        return out
    }

    private func saveStatusMap(_ map: [String: RecordingStatus]) {
        defaults.set(map.mapValues { $0.rawValue }, forKey: statusKey)
    }

    private func migrateStatusKey(from old: String, to new: String) {
        var map = loadStatusMap()
        if let s = map.removeValue(forKey: old) {
            map[new] = s
            saveStatusMap(map)
        }
    }

    // MARK: - Static helpers

    static func sanitize(_ s: String, preserveExt ext: String = "") -> String {
        var trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ext.isEmpty, trimmed.lowercased().hasSuffix("." + ext.lowercased()) {
            trimmed = String(trimmed.dropLast(ext.count + 1))
        }
        // Strip characters that are illegal on macOS paths.
        trimmed = trimmed.components(separatedBy: CharacterSet(charactersIn: ":/\\")).joined()
        if trimmed.isEmpty { return "" }
        return ext.isEmpty ? trimmed : trimmed + "." + ext
    }

    /// If base already exists on disk, find the next free " (n)" variant.
    static func uniqueURL(base: URL) -> URL {
        let dir = base.deletingLastPathComponent()
        let stem = base.deletingPathExtension().lastPathComponent
        let ext  = base.pathExtension
        var n = 1
        while true {
            let name = ext.isEmpty ? "\(stem) (\(n))" : "\(stem) (\(n)).\(ext)"
            let candidate = dir.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            n += 1
        }
    }

    // MARK: Folder watching

    private func startWatching(_ url: URL) {
        stopWatching()
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        monitorFD = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .rename, .delete, .attrib],
            queue: .main
        )
        source.setEventHandler { [weak self] in self?.scheduleRescan() }
        source.setCancelHandler { [weak self] in
            guard let self else { return }
            if self.monitorFD >= 0 { close(self.monitorFD); self.monitorFD = -1 }
        }
        monitor = source
        source.resume()
    }

    private func stopWatching() {
        monitor?.cancel()
        monitor = nil
        rescanDebounce?.cancel()
    }

    private func scheduleRescan() {
        rescanDebounce?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.rescan() }
        rescanDebounce = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }
}

// MARK: - Audio player (singleton)

@MainActor
final class AudioPlayer: ObservableObject {
    static let shared = AudioPlayer()
    @Published var playingURL: URL?
    @Published var progress: Double = 0

    private var player: AVAudioPlayer?
    private var timer: Timer?

    func toggle(_ url: URL) {
        if playingURL == url { stop() } else { play(url) }
    }

    func play(_ url: URL) {
        stop()
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.prepareToPlay()
            guard p.play() else { return }
            player = p
            playingURL = url
            timer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, let p = self.player else { return }
                    self.progress = p.duration > 0 ? p.currentTime / p.duration : 0
                    if !p.isPlaying && p.currentTime >= p.duration { self.stop() }
                }
            }
        } catch {
            AppLog.error("audio.play: \(error.localizedDescription)")
            NSSound.beep()
        }
    }

    func stop() {
        player?.stop()
        player = nil
        playingURL = nil
        progress = 0
        timer?.invalidate()
        timer = nil
    }
}
