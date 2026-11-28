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
    private var lastImageKey: String = ""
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
        let c1 = store.user.colorStart
        let c2 = store.user.colorEnd
        let appearance = item.button?.effectiveAppearance ?? NSAppearance(named: .darkAqua)!
        // Issue #1 (Klarstellung 28.11.): the colour travels in TIME across
        // the 5-minute window, not spatially across the glyphs: colour 1 at
        // -2.5 min, system (label) colour at the ±0 point, colour 2 at +2.5.
        let p = FuzzyEngine.progress(for: now)
        var sys = UserConfig.HexColor(red: 1, green: 1, blue: 1)
        appearance.performAsCurrentDrawingAppearance {
            let s = NSColor.labelColor.usingColorSpace(.sRGB) ?? .labelColor
            sys = UserConfig.HexColor(red: s.redComponent,
                                      green: s.greenComponent,
                                      blue: s.blueComponent)
        }
        let blended = FuzzyEngine.blend(start: c1, system: sys, end: c2, at: p)
        let key = "\(text)|\(blended)"
        guard key != lastImageKey else { return }
        lastImageKey = key

        let button = item.button
        let attr = NSAttributedString(string: text, attributes: [
            .font: NSFont.menuBarFont(ofSize: 0),
            .foregroundColor: NSColor(srgbRed: blended.red, green: blended.green,
                                      blue: blended.blue, alpha: 1),
        ])
        button?.image = nil
        button?.imagePosition = .noImage
        button?.attributedTitle = attr
    }

    private func buildMenu() {
        let menu = NSMenu()
        // Issue #2: left click opens this menu — calendar popup on top.
        // Disabled item: clicking the calendar must not close the menu.
        let popup = NSMenuItem()
        popup.isEnabled = false
        let host = NSHostingView(rootView: CalendarPopupView())
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        popup.view = host
        menu.addItem(popup)
        menu.addItem(.separator())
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
