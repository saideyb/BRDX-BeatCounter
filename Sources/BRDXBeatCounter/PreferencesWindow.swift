import AppKit
import SwiftUI

@MainActor
enum PreferencesWindow {
    private static var controller: NSWindowController?

    static func show() {
        if let c = controller, let w = c.window {
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let hosting = NSHostingController(rootView: PreferencesView().environmentObject(Preferences.shared))
        let w = NSWindow(contentViewController: hosting)
        w.title = "Preferências"
        w.styleMask = [.titled, .closable]
        w.setContentSize(NSSize(width: 420, height: 340))
        w.center()
        let c = NSWindowController(window: w)
        controller = c
        c.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in
            controller = nil
        }
    }
}

struct PreferencesView: View {
    @EnvironmentObject var prefs: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("APRESENTAÇÃO").font(.system(size: 10, weight: .semibold)).tracking(2).foregroundStyle(.secondary)
                Toggle("Mostrar ícone na Dock", isOn: $prefs.showDockIcon)
                Toggle("Mostrar ícone na menu bar", isOn: $prefs.showMenuBarItem)
                Text("Desliga a Dock se quiseres apenas o ícone na menu bar. Pelo menos um deve estar ligado.")
                    .font(.system(size: 11)).foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("MENU BAR").font(.system(size: 10, weight: .semibold)).tracking(2).foregroundStyle(.secondary)
                Toggle("Mostrar próximo número ao lado do ícone", isOn: $prefs.menuBarShowNumber)
                    .disabled(!prefs.showMenuBarItem)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("ATALHO GLOBAL").font(.system(size: 10, weight: .semibold)).tracking(2).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Text("Copiar próximo número")
                    Spacer()
                    Text("⌃⌥⌘N")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.white.opacity(0.06))
                        .cornerRadius(5)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.white.opacity(0.1)))
                }
                Text("Funciona em qualquer app — ex. dentro do save dialog do FL Studio.")
                    .font(.system(size: 11)).foregroundStyle(.tertiary)
            }

            Spacer()
        }
        .padding(22)
        .frame(width: 420, height: 340)
        .onChange(of: prefs.showDockIcon) { _, new in
            // Guard: if user turns off dock AND menu bar is off, force menu bar back on
            if !new && !prefs.showMenuBarItem {
                prefs.showMenuBarItem = true
            }
        }
        .onChange(of: prefs.showMenuBarItem) { _, new in
            if !new && !prefs.showDockIcon {
                prefs.showDockIcon = true
            }
        }
    }
}
