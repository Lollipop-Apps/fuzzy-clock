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
        let match: NSAppearance.Name? = appearance.bestMatch(from: [.aqua, .darkAqua])
        let key = "\(text)|\(c1)|\(c2)|\(match?.rawValue ?? "")"
        guard key != lastImageKey else { return }
        lastImageKey = key

        let button = item.button
        appearance.performAsCurrentDrawingAppearance {
            button?.image = Self.gradientLabel(text: text, start: c1, end: c2)
        }
        button?.attributedTitle = NSAttributedString(string: "")
        button?.imagePosition = .imageOnly
    }

    /// Renders the fuzzy text filled with a horizontal 3-stop gradient:
    /// left colour → system (label) colour at the centre → right colour.
    private static func gradientLabel(text: String,
                                      start: UserConfig.HexColor,
                                      end: UserConfig.HexColor) -> NSImage {
        let font = NSFont.menuBarFont(ofSize: 0)
        let attr = NSAttributedString(string: text, attributes: [.font: font])
        let textSize = attr.size()
        let pad: CGFloat = 3
        let size = NSSize(width: ceil(textSize.width) + pad * 2,
                          height: ceil(textSize.height) + pad * 2)

        let image = NSImage(size: size, flipped: false) { rect in
            // 1. glyphs as mask
            let textRect = NSRect(x: pad, y: pad,
                                  width: textSize.width, height: textSize.height)
            NSColor.labelColor.set()
            attr.draw(in: textRect)
            // 2. gradient over the glyphs only (system colour resolved for the
            //    drawing appearance as the centre stop)
            let sys = NSColor.labelColor.usingColorSpace(.sRGB) ?? .labelColor
            let sysHex = UserConfig.HexColor(red: sys.redComponent,
                                             green: sys.greenComponent,
                                             blue: sys.blueComponent)
            let colors = [
                NSColor(srgbRed: start.red, green: start.green, blue: start.blue, alpha: 1),
                NSColor(srgbRed: sysHex.red, green: sysHex.green, blue: sysHex.blue, alpha: 1),
                NSColor(srgbRed: end.red, green: end.green, blue: end.blue, alpha: 1)
            ]
            if let gradient = NSGradient(colors: colors, atLocations: [0, 0.5, 1],
                                         colorSpace: .sRGB) {
                NSGraphicsContext.current?.compositingOperation = .sourceAtop
                gradient.draw(in: rect, angle: 0)
            }
            return true
        }
        image.isTemplate = false
        return image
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
