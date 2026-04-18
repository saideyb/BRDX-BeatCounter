import SwiftUI
import AppKit

@main
struct BRDXBeatCounterApp: App {
    @StateObject private var store = BeatStore()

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
                Button("Recarregar") { store.rescan() }
                    .keyboardShortcut("r", modifiers: [.command])
            }
        }
    }
}
