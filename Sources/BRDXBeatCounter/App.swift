import SwiftUI
import AppKit
import Carbon.HIToolbox

@main
struct BRDXBeatCounterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = BeatStore()
    @StateObject private var recStore = RecordingStore()
    @StateObject private var prefs = Preferences.shared
    @State private var globalHotKey: GlobalHotKey?
    @State private var mode: AppMode = .beats

    init() {
        installCrashHandlers()
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        AppLog.info("===== BRDX BeatCounter launched (v\(version) build \(build)) =====")
        AppLog.info("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        AppLog.info("Log file: \(AppLog.logFileURL.path)")
    }

    var body: some Scene {
        WindowGroup("BRDX BeatCounter", id: "main") {
            ContentView(mode: $mode)
                .environmentObject(store)
                .environmentObject(recStore)
                .environmentObject(prefs)
                .frame(minWidth: 900, minHeight: 560)
                .onAppear {
                    store.restoreLastFolder()
                    recStore.restoreLast()
                    registerGlobalHotKey()
                    installStatusBar()
                }
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("Sobre BRDX BeatCounter") {
                    AboutWindow.show()
                }
            }
            CommandGroup(replacing: .help) {
                Button("Guia de uso") {
                    AboutWindow.show()
                }
                .keyboardShortcut("?", modifiers: [.command])
            }
            CommandGroup(replacing: .newItem) {
                Button("Abrir Pasta de Beats…") { store.pickFolder() }
                    .keyboardShortcut("o", modifiers: [.command])
                Button("Abrir Pasta de Sons…") { recStore.pickRoot() }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
            }
            CommandMenu("Vista") {
                Button("Beats") { mode = .beats }
                    .keyboardShortcut("1", modifiers: [.command])
                Button("Sons") { mode = .sons }
                    .keyboardShortcut("2", modifiers: [.command])
            }
            CommandGroup(after: .appSettings) {
                Button("Preferências…") { PreferencesWindow.show() }
                    .keyboardShortcut(",", modifiers: [.command])
            }
            CommandMenu("Beats") {
                Button("Copiar próximo número") { store.copyNextNumberToClipboard() }
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                Text("Atalho global: ⌃⌥⌘N")
                Divider()
                Button("Abrir projeto do beat atual") {
                    if let item = store.activeItem { store.openProject(for: item) }
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                .disabled(store.activeItem == nil)
                Divider()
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

    /// Register the system-wide shortcut ⌃⌥⌘N that copies the next beat number
    /// to the clipboard even when another app (e.g. FL Studio) is in the foreground.
    private func registerGlobalHotKey() {
        guard globalHotKey == nil else { return }
        let keyCode = UInt32(kVK_ANSI_N)
        let modifiers: UInt32 = UInt32(cmdKey | optionKey | controlKey)
        globalHotKey = GlobalHotKey(keyCode: keyCode, modifiers: modifiers) { [weak store] in
            store?.copyNextNumberToClipboard()
        }
        if globalHotKey != nil {
            AppLog.info("Global hotkey ⌃⌥⌘N registered")
        }
    }

    private func installStatusBar() {
        guard appDelegate.statusBar == nil else { return }
        appDelegate.statusBar = StatusBarController(store: store)
        AppLog.info("StatusBarController installed")
    }
}
