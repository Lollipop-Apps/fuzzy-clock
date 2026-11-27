import AppKit
import SwiftUI

/// Owns the NSStatusItem: fuzzy text + interpolated color, refreshed every 5 s.
/// NSStatusItem is used (not MenuBarExtra) because MenuBarExtra renders its
/// label as a template image — custom colors would be lost.
@MainActor
final class StatusController: NSObject {
    private let store: ConfigStore
    private let item: NSStatusItem
    private var timer: Timer?
    private lazy var settingsWindow: NSWindow = makeSettingsWindow()

    private func makeSettingsWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 580, height: 460),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered, defer: false)
        window.title = "Fuzzy Clock Einstellungen"
        window.isReleasedWhenClosed = false
        window.center()
        window.contentView = NSHostingView(rootView: SettingsView())
        return window
    }

    init(store: ConfigStore) {
        self.store = store
        self.item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        buildMenu()
        timer = Timer.scheduledTimer(timeInterval: 5, target: self,
                                     selector: #selector(tick), userInfo: nil, repeats: true)
        refresh()
    }

    @objc private func tick() { refresh() }

    func refresh() {
        let now = Date()
        let text = FuzzyEngine.text(for: now, config: store.active)
        let t = FuzzyEngine.progress(for: now)
        let c1 = store.user.colorStart
        let c2 = store.user.colorEnd
        let color = NSColor(
            srgbRed:   c1.red   + (c2.red   - c1.red)   * t,
            green:     c1.green + (c2.green - c1.green) * t,
            blue:      c1.blue  + (c2.blue  - c1.blue)  * t,
            alpha:     1)
        item.button?.attributedTitle = NSAttributedString(string: text, attributes: [
            .foregroundColor: color.usingColorSpace(.deviceRGB) ?? color,
            .font: NSFont.menuBarFont(ofSize: 0)
        ])
    }

    private func buildMenu() {
        let menu = NSMenu()
        let settings = NSMenuItem(title: "Einstellungen…",
                                  action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Fuzzy Clock beenden",
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
    }

    @objc private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow.makeKeyAndOrderFront(nil)
    }
}
