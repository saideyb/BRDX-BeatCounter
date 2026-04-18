import SwiftUI
import AppKit

@main
struct BRDXBeatCounterApp: App {
    @StateObject private var store = BeatStore()

    init() {
        installCrashHandlers()
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        AppLog.info("===== BRDX BeatCounter launched (v\(version) build \(build)) =====")
        AppLog.info("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        AppLog.info("Log file: \(AppLog.logFileURL.path)")
    }

    var body: some Scene {
        WindowGroup("BRDX BeatCounter") {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 900, minHeight: 560)
                .onAppear { store.restoreLastFolder() }
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Abrir Pasta…") { store.pickFolder() }
                    .keyboardShortcut("o", modifiers: [.command])
            }
            CommandMenu("Beats") {
                Button("Próximo") { store.move(1) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                Button("Anterior") { store.move(-1) }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                Button("Marcar / Desmarcar") { store.toggleDone() }
                    .keyboardShortcut(.return, modifiers: [])
                Button("Próximo por fazer") { store.jumpNextUndone() }
                    .keyboardShortcut(.space, modifiers: [])
                Divider()
                Button("Marcar todos como feitos") { store.markAllDone() }
                    .keyboardShortcut("d", modifiers: [.command, .shift])
                Button("Desmarcar todos") { store.unmarkAllDone() }
                    .keyboardShortcut("u", modifiers: [.command, .shift])
                Divider()
                Button("Recarregar") { store.rescan() }
                    .keyboardShortcut("r", modifiers: [.command])
            }
            CommandMenu("Logs") {
                Button("Mostrar log no Finder") {
                    AppLog.info("User opened log file in Finder")
                    AppLog.revealLogFileInFinder()
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
                Button("Copiar caminho do log") {
                    AppLog.copyLogPathToClipboard()
                    AppLog.info("User copied log path to clipboard")
                }
            }
        }
    }
}
