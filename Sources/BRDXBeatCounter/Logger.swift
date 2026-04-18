import Foundation
import AppKit
import os

/// Unified logger that writes to both the system log (os.Logger) and a plain-text file
/// under ~/Library/Logs/BRDX BeatCounter/app.log so the user can easily share it.
enum AppLog {
    static let subsystem = "com.brdx.beatcounter"
    private static let osLog = Logger(subsystem: subsystem, category: "app")

    static let logFileURL: URL = {
        let fm = FileManager.default
        let dir = fm.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs", isDirectory: true)
            .appendingPathComponent("BRDX BeatCounter", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("app.log")
    }()

    private static let queue = DispatchQueue(label: "brdx.logger", qos: .utility)
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return f
    }()

    enum Level: String { case info = "INFO", warn = "WARN", error = "ERROR" }

    static func info(_ msg: @autoclosure () -> String, file: String = #fileID, line: Int = #line) {
        write(.info, msg(), file: file, line: line)
    }
    static func warn(_ msg: @autoclosure () -> String, file: String = #fileID, line: Int = #line) {
        write(.warn, msg(), file: file, line: line)
    }
    static func error(_ msg: @autoclosure () -> String, file: String = #fileID, line: Int = #line) {
        write(.error, msg(), file: file, line: line)
    }

    private static func write(_ level: Level, _ msg: String, file: String, line: Int) {
        let ts = dateFormatter.string(from: Date())
        let shortFile = (file as NSString).lastPathComponent
        let fullLine = "\(ts) [\(level.rawValue)] \(shortFile):\(line) — \(msg)\n"

        switch level {
        case .info:  osLog.info("\(msg, privacy: .public)")
        case .warn:  osLog.warning("\(msg, privacy: .public)")
        case .error: osLog.error("\(msg, privacy: .public)")
        }

        queue.async {
            rotateIfNeeded()
            if let data = fullLine.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: logFileURL.path) {
                    if let handle = try? FileHandle(forWritingTo: logFileURL) {
                        defer { try? handle.close() }
                        try? handle.seekToEnd()
                        try? handle.write(contentsOf: data)
                    }
                } else {
                    try? data.write(to: logFileURL)
                }
            }
        }
    }

    /// If the log file exceeds ~2 MB, roll it to app.log.1 so we keep one archived file.
    private static func rotateIfNeeded() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: logFileURL.path),
              let attrs = try? fm.attributesOfItem(atPath: logFileURL.path),
              let size = attrs[.size] as? UInt64, size > 2_000_000 else { return }
        let archive = logFileURL.deletingLastPathComponent().appendingPathComponent("app.log.1")
        try? fm.removeItem(at: archive)
        try? fm.moveItem(at: logFileURL, to: archive)
    }

    // MARK: - UI actions

    static func revealLogFileInFinder() {
        if !FileManager.default.fileExists(atPath: logFileURL.path) {
            try? "".write(to: logFileURL, atomically: true, encoding: .utf8)
        }
        NSWorkspace.shared.activateFileViewerSelecting([logFileURL])
    }

    static func copyLogPathToClipboard() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(logFileURL.path, forType: .string)
    }
}

/// Install a top-level uncaught exception handler and signal handlers so crashes
/// leave a breadcrumb in the log file.
func installCrashHandlers() {
    NSSetUncaughtExceptionHandler { exc in
        AppLog.error("UncaughtException: \(exc.name.rawValue) — \(exc.reason ?? "no reason")")
        AppLog.error("Stack: \(exc.callStackSymbols.joined(separator: "\n"))")
    }
    for sig in [SIGABRT, SIGILL, SIGSEGV, SIGFPE, SIGBUS, SIGPIPE] {
        signal(sig) { s in
            // Minimal, async-signal-unsafe but best-effort — app is crashing anyway.
            let msg = "Signal received: \(s)\n"
            if let data = msg.data(using: .utf8),
               let h = try? FileHandle(forWritingTo: AppLog.logFileURL) {
                try? h.seekToEnd()
                try? h.write(contentsOf: data)
                try? h.close()
            }
            signal(s, SIG_DFL)
            raise(s)
        }
    }
}
