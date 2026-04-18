import AppKit
import SwiftUI

/// A small floating HUD that appears briefly at the top-center of the active screen.
/// Used to confirm things like "copied next beat number" without stealing focus
/// from the user's DAW.
enum Toast {
    private static var currentPanel: NSPanel?

    static func show(title: String, subtitle: String, duration: TimeInterval = 1.4) {
        DispatchQueue.main.async {
            currentPanel?.orderOut(nil)
            currentPanel = nil

            let content = ToastView(title: title, subtitle: subtitle)
            let hosting = NSHostingView(rootView: content)
            hosting.frame = NSRect(x: 0, y: 0, width: 260, height: 78)

            let panel = NSPanel(
                contentRect: hosting.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .statusBar
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hasShadow = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            panel.ignoresMouseEvents = true
            panel.contentView = hosting

            let screen = NSScreen.main ?? NSScreen.screens.first!
            let frame = screen.visibleFrame
            let panelSize = hosting.frame.size
            let origin = NSPoint(
                x: frame.midX - panelSize.width / 2,
                y: frame.maxY - panelSize.height - 20
            )
            panel.setFrameOrigin(origin)
            panel.orderFrontRegardless()

            currentPanel = panel
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                if panel === currentPanel {
                    panel.orderOut(nil)
                    currentPanel = nil
                }
            }
        }
    }
}

private struct ToastView: View {
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color(red: 0.18, green: 0.88, blue: 0.48))
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(Color(red: 0.03, green: 0.16, blue: 0.08))
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(subtitle)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(red: 0.08, green: 0.08, blue: 0.09).opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .preferredColorScheme(.dark)
        .frame(width: 260, height: 78)
    }
}
