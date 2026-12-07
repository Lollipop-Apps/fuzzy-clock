import AppKit
import SwiftUI

/// Owns the NSStatusItem: fuzzy text + interpolated color, refreshed every 5 s.
/// NSStatusItem is used (not MenuBarExtra) because MenuBarExtra renders its
/// label as a template image — custom colors would be lost.
@MainActor
final class StatusController: NSObject, NSMenuDelegate {
  private let store: ConfigStore
  private let item: NSStatusItem
  private var timer: Timer?
  private var lastImageKey: String = ""
  private var settingsWindow: NSWindow?
  /// View item of the calendar popup — rebuilt on every menu open so the
  /// first frame shows the current time (see menuNeedsUpdate).
  private var popupItem: NSMenuItem?
  /// Issue #3: kept as references so refresh() can re-label them on language switch.
  private var localizedMenuItems: (settings: NSMenuItem, quit: NSMenuItem)?

  private func makeSettingsWindow() -> NSWindow {
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 780, height: 560),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered, defer: false)
    // Title sits above the narrow sidebar (~125pt between traffic lights and
    // sidebar toggle) — "Fuzzy Clock Einstellungen" never fit there (07.12.).
    window.title = "⚙️ Fuzzy Clock"
    window.isReleasedWhenClosed = false
    // Responsive: user can resize; sidebar + centered column reflow.
    // Size/position persist.
    window.contentMinSize = NSSize(width: 620, height: 420)
    window.setFrameAutosaveName("FuzzyClockSettings")
    if window.frameAutosaveName.isEmpty || !window.setFrameUsingName("FuzzyClockSettings") {
      window.center()
    }
    window.contentView = NSHostingView(rootView: SettingsView())
    return window
  }

  init(store: ConfigStore) {
    self.store = store
    self.item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    super.init()
    buildMenu()
    timer = Timer.scheduledTimer(
      timeInterval: 5, target: self,
      selector: #selector(tick), userInfo: nil, repeats: true)
    refresh()
  }

  @objc private func tick() {
    store.reloadIfChanged()
    refresh()
  }

  func refresh() {
    // Issue #3: the language is switchable in-app, so keep status-menu labels
    // in sync with the ACTIVE language (cheap compares). The window title is
    // the brand name with gear glyph — language-neutral, no re-labeling.
    let lang = store.activeLanguage
    if let items = localizedMenuItems {
      let settingsTitle = L10n.t("menu_settings", lang)
      if items.settings.title != settingsTitle { items.settings.title = settingsTitle }
      let quitTitle = L10n.t("menu_quit", lang)
      if items.quit.title != quitTitle { items.quit.title = quitTitle }
    }

    let now = Date()
    let text = FuzzyEngine.text(for: now, config: store.active)
    let c1 = store.user.colorStart
    let c2 = store.user.colorEnd
    // Sicher: .darkAqua ist ein systemdefinierter Appearance-Name, immer vorhanden.
    let appearance = item.button?.effectiveAppearance ?? NSAppearance(named: .darkAqua)!
    // Issue #1 (Klarstellung 28.11.): the colour travels in TIME across
    // the 5-minute window, not spatially across the glyphs: colour 1 at
    // -2.5 min, system (label) colour at the ±0 point, colour 2 at +2.5.
    let p = FuzzyEngine.progress(for: now)
    var sys = UserConfig.HexColor(red: 1, green: 1, blue: 1)
    appearance.performAsCurrentDrawingAppearance {
      let s = NSColor.labelColor.usingColorSpace(.sRGB) ?? .labelColor
      sys = UserConfig.HexColor(
        red: s.redComponent,
        green: s.greenComponent,
        blue: s.blueComponent)
    }
    let blended = FuzzyEngine.blend(start: c1, system: sys, end: c2, at: p)
    let key = "\(text)|\(blended)"
    guard key != lastImageKey else { return }
    lastImageKey = key

    let button = item.button
    let attr = NSAttributedString(
      string: text,
      attributes: [
        .font: NSFont.menuBarFont(ofSize: 0),
        .foregroundColor: NSColor(
          srgbRed: blended.red, green: blended.green,
          blue: blended.blue, alpha: 1),
      ])
    // Issue #9: dunkle 20%-Pille, damit helle Nutzerfarben auf hellem
    // Desktop lesbar bleiben. Hintergrund als gezeichnetes Image, nicht als
    // .backgroundColor-Attribut: die Titel-Renderung von NSButtonCell
    // unterstützt laut Doku kein Background-Attribut (verifiziert per
    // Pixelprobe — Attribut wurde schlicht ignoriert).
    let textSize = attr.size()
    let barH = button?.bounds.height ?? 22
    let pillSize = NSSize(
      width: ceil(textSize.width) + 10, height: max(barH - 4, ceil(textSize.height) + 2))
    let pill = NSImage(size: pillSize, flipped: false) { rect in
      NSColor.black.withAlphaComponent(0.2).setFill()
      NSBezierPath(roundedRect: rect, xRadius: rect.height / 2, yRadius: rect.height / 2).fill()
      attr.draw(at: NSPoint(x: 5, y: (rect.height - textSize.height) / 2))
      return true
    }
    // Kein Template: System-Färbung würde die Nutzerfarben zerstören (vgl.
    // Entscheidung #3, MenuBarExtra).
    pill.isTemplate = false
    button?.attributedTitle = NSAttributedString(string: "")
    button?.image = pill
    button?.imagePosition = .imageOnly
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
    popupItem = popup
    menu.addItem(popup)
    menu.addItem(.separator())
    let settings = NSMenuItem(
      title: L10n.t("menu_settings", store.activeLanguage),
      action: #selector(openSettings), keyEquivalent: ",")
    settings.target = self
    menu.addItem(settings)
    menu.addItem(.separator())
    let quit = NSMenuItem(
      title: L10n.t("menu_quit", store.activeLanguage),
      action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    menu.addItem(quit)
    item.menu = menu
    menu.delegate = self
    localizedMenuItems = (settings, quit)
  }

  // MARK: - NSMenuDelegate

  /// Called before every menu open: rebuild the calendar host view so its
  /// FIRST frame carries the current time. The view is created once at launch
  /// and SwiftUI only re-renders it on TimelineView ticks — without the
  /// rebuild the open menu shows the last pre-open frame for up to a second.
  func menuNeedsUpdate(_ menu: NSMenu) {
    guard let popupItem else { return }
    let host = NSHostingView(rootView: CalendarPopupView())
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    popupItem.view = host
  }

  @objc private func openSettings() { showSettings() }

  /// Also reachable without a menu bar click (test hook: `FuzzyClock --settings`).
  func showSettings() {
    NSApp.activate(ignoringOtherApps: true)
    if settingsWindow == nil { settingsWindow = makeSettingsWindow() }
    settingsWindow?.makeKeyAndOrderFront(nil)
    // Fill the backing store even when the window can't reach the screen
    // (locked display, CI): window captures and cacheDisplay stay valid.
    settingsWindow?.display()
  }
}
