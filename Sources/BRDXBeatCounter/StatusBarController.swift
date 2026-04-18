import AppKit
import SwiftUI
import Combine

/// Owns the NSStatusItem and the popover that hangs off it.
/// Title on the menu bar shows the next beat number; clicking opens the popover.
@MainActor
final class StatusBarController: NSObject {
    private var statusItem: NSStatusItem?
    private let popover: NSPopover
    private let store: BeatStore
    private var cancellables: Set<AnyCancellable> = []

    init(store: BeatStore) {
        self.store = store
        self.popover = NSPopover()
        self.popover.behavior = .transient
        self.popover.animates = true
        super.init()

        rebuild()
        subscribe()

        NotificationCenter.default.addObserver(
            self, selector: #selector(rebuild),
            name: .menuBarVisibilityChanged, object: nil
        )
    }

    private func subscribe() {
        // Update the title when the store changes. Debounce to avoid thrash.
        store.objectWillChange
            .receive(on: DispatchQueue.main)
            .debounce(for: .milliseconds(80), scheduler: DispatchQueue.main)
            .sink { [weak self] in self?.updateTitle() }
            .store(in: &cancellables)

        Preferences.shared.$menuBarShowNumber
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateTitle() }
            .store(in: &cancellables)
    }

    @objc private func rebuild() {
        let show = Preferences.shared.showMenuBarItem
        if show {
            if statusItem == nil { createStatusItem() }
        } else {
            if let item = statusItem {
                NSStatusBar.system.removeStatusItem(item)
                statusItem = nil
            }
        }
    }

    private func createStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "metronome.fill", accessibilityDescription: "BRDX BeatCounter")
            button.image?.size = NSSize(width: 14, height: 14)
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(togglePopover)
        }
        statusItem = item
        updateTitle()

        popover.contentSize = NSSize(width: 320, height: 440)
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView()
                .environmentObject(store)
                .environmentObject(Preferences.shared)
        )
    }

    private func updateTitle() {
        guard let button = statusItem?.button else { return }
        let showNumber = Preferences.shared.menuBarShowNumber
        if showNumber && store.total > 0 {
            button.title = " \(store.formattedNextNumber)"
        } else {
            button.title = ""
        }
    }

    @objc private func togglePopover() {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    func closePopover() {
        popover.performClose(nil)
    }
}
