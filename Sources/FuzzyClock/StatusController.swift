import AppKit
import Combine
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
  private var workspaceObservers: [NSObjectProtocol] = []
  private var settingsWindow: NSWindow?
  /// View item of the calendar popup — rebuilt on every menu open so the
  /// first frame shows the current time (see menuNeedsUpdate).
  private var popupItem: NSMenuItem?
  /// Issue #3: kept as references so refresh() can re-label them on language switch.
  private var localizedMenuItems: (settings: NSMenuItem, quit: NSMenuItem)?
  /// Hysteresis state for pillFill: side the pill was filled with last.
  private var lastPillLight = false
  /// Best known desktop luminance; refreshed by the gated poll below.
  private var wallpaperLum: Double?
  private var wallpaperPollAt = Date.distantPast
  private var wallpaperSampling = false
  /// Abo auf die Setting-Änderung von „Automatische Anpassung an
  /// Hintergrundfarbe" (`ConfigStore.$user`, @Published) — der Toggle wirkt
  /// ohne Neustart.
  private var autoAdaptCancellable: AnyCancellable?
  /// File-source cache keyed by URL + content-modification date; negatives
  /// (folder URLs, unreadable files) are cached too so they are not
  /// re-decoded every poll.
  private var wallpaperFileCache: (key: String, lum: Double?)?
  /// Gate der gesamten Hintergrund-Anpassung (Settings-Toggle „Automatische
  /// Anpassung an Hintergrundfarbe", Default AN = Verhalten von 0.4.2).
  /// AUS: kein `Wallpaper`-Aufruf, kein Poll, kein TCC-Prompt.
  private var autoAdaptEnabled: Bool { store.user.autoAdaptBackground }
  /// Poll cadence for the wallpaper source — the desktop rotates on minute
  /// scale, so 60 s is plenty. Tunable without rebuild:
  /// `defaults write de.lollipop-apps.fuzzyclock wallpaperPollSeconds -int 30`.
  private static var pollSeconds: TimeInterval {
    let v = UserDefaults.standard.double(forKey: "wallpaperPollSeconds")
    return v > 0 ? v : 60
  }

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
    // Spaces may carry their own wallpaper (Mission Control → Desktop rechts
    // klicken). Anders als Wallpaper-Wechsel hat Apple dafür EIN offizielles
    // Event (activeSpaceDidChangeNotification, Doku 11.12. verifiziert) —
    // nutzen wir für sofortiges Re-Sampling; der 60-s-Poll bleibt Backstop.
    // didChangeScreenParameters (hängt an NSApplication, Default-Center)
    // deckt Display-An-/Abbauen ab (Docking).
    let observers: [(NotificationCenter, NSNotification.Name)] = [
      (NSWorkspace.shared.notificationCenter, NSWorkspace.activeSpaceDidChangeNotification),
      (NotificationCenter.default, NSApplication.didChangeScreenParametersNotification),
    ]
    for (center, name) in observers {
      workspaceObservers.append(
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
          Task { @MainActor [weak self] in self?.desktopEnvironmentChanged() }
        })
    }
    // Der Toggle „Automatische Anpassung an Hintergrundfarbe" wirkt ohne
    // Neustart: ConfigStore.user ist @Published, wir reagieren auf seine
    // Änderung. removeDuplicates VOR dropFirst (Review-Befund NITPICK-1,
    // 14.12.): sonst verliert dropFirst den Vergleichswert der
    // Initial-Emission und der erste fremde Config-Edit nach dem Start feuert
    // einen überflüssigen Handler-Lauf. dropFirst verwirft die Initial-
    // Emission — der Anfangszustand wird ohnehin bei jedem refresh() über
    // autoAdaptEnabled frisch gelesen.
    autoAdaptCancellable = store.$user
      .map(\.autoAdaptBackground)
      .removeDuplicates()
      .dropFirst()
      .sink { [weak self] enabled in
        // @Published feuert im willSet — der MainActor-Hop stellt sicher,
        // dass store.user bei Handlerlauf schon den neuen Wert trägt.
        Task { @MainActor [weak self] in self?.autoAdaptSettingChanged(enabled) }
      }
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
    // Issue #9, adaptiv nachgeschärft (11.12.): Füllseite + Intensität der
    // Pille gegen den tatsächlichen Desktop (Detail-Kommentar unten).
    let fill = FuzzyEngine.pillFill(
      text: blended, wallpaperLum: wallpaperLuminance(now: now), preferred: lastPillLight)
    lastPillLight = fill.light
    let key = "\(text)|\(blended)|\(fill)"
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
    // Issue #9, adaptiv nachgeschärft (11.12.): WCAG-AA-Kontrast (≥ 4.5:1)
    // der Schrift auf dem echten Desktop. FuzzyEngine.pillFill rechnet
    // Füllseite und Intensität aus Text- und Wallpaper-Luminanz: heller
    // Text auf hellem Grund → dunkle Pille, dunkler Text auf dunklem Grund
    // → helle Pille, sonst kaum sichtbar. macOS wirft kein offizielles
    // Wallpaper-Change-Event (Doku 11.12. verifiziert), darum pollen wir
    // desktopImageURL im bestehenden 5s-Tick. Hintergrund als gezeichnetes
    // Image, nicht als .backgroundColor-Attribut: die Titel-Renderung von
    // NSButtonCell unterstützt laut Doku kein Background-Attribut
    // (verifiziert per Pixelprobe — Attribut wurde schlicht ignoriert).
    let textSize = attr.size()
    let barH = button?.bounds.height ?? 22
    let pillSize = NSSize(
      width: ceil(textSize.width) + 10, height: max(barH - 4, ceil(textSize.height) + 2))
    let pill = NSImage(size: pillSize, flipped: false) { rect in
      (fill.light ? NSColor.white : NSColor.black).withAlphaComponent(fill.alpha).setFill()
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

  /// Space switch or display reconfiguration: re-sample the strip once the
  /// switch animation has settled. Debounced — fast swipes post repeatedly.
  private func desktopEnvironmentChanged() {
    guard autoAdaptEnabled,
      Date().timeIntervalSince(wallpaperPollAt) > 2, !wallpaperSampling
    else { return }
    wallpaperPollAt = Date()
    Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(400))
      self.pollWallpaper()
    }
  }

  /// Best known desktop luminance behind the status item; triggers a poll
  /// when the (configurable, default 60 s) cadence is due and returns the
  /// last known value meanwhile. No public wallpaper-change event exists in
  /// macOS (Doku 11.12. verifiziert), so polling is the official path.
  /// Mit ausgeschalteter Hintergrund-Anpassung: immer nil — kein Poll, die
  /// Pille läuft auf dem nil-Fallback der Engine.
  private func wallpaperLuminance(now: Date) -> Double? {
    guard autoAdaptEnabled else { return nil }
    if now.timeIntervalSince(wallpaperPollAt) >= Self.pollSeconds, !wallpaperSampling {
      wallpaperPollAt = now
      pollWallpaper()
    }
    return wallpaperLum
  }

  private func pollWallpaper() {
    // Authoritative Gate: jeder Pfad, der Wallpaper.swift erreicht (Dekoder
    // der Datei-Quelle oder ScreenCaptureKit-Capture — und damit der
    // Bildschirmaufnahme-TCC), läuft hier durch. Die Guards der Aufrufer
    // allein reichen nicht, denn der verzögerte Space-Trigger kann ein
    // Umschalten auf AUS überleben.
    guard autoAdaptEnabled else { return }
    // 1) File source: permission-free, exact for single-image wallpapers.
    if let fileLum = fileSourceLuminance() {
      applyWallpaperLum(fileLum)
      return
    }
    // 2) Ground truth via ScreenCaptureKit (folder shuffle, dynamic .heic):
    //    the rendered menu-bar strip, async; redraws when the value arrives.
    guard let screen = item.button?.window?.screen ?? NSScreen.main else { return }
    wallpaperSampling = true
    Task { @MainActor [weak self] in
      let lum = await Wallpaper.menuBarStripLuminance(on: screen)
      guard let self else { return }
      self.wallpaperSampling = false
      self.applyWallpaperLum(lum)
    }
  }

  /// Luminance from `desktopImageURL` if it points at a real image file.
  /// Folder shuffles return the FOLDER (verified on Thomas' machine) and
  /// dynamic .heic resolve nowhere — both yield nil and go to sampling.
  private func fileSourceLuminance() -> Double? {
    guard let screen = item.button?.window?.screen ?? NSScreen.main,
      let url = NSWorkspace.shared.desktopImageURL(for: screen)
    else { return nil }
    let vals = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isDirectoryKey])
    let mod = vals?.contentModificationDate
    let key = "\(url.path)#\(mod?.timeIntervalSince1970 ?? -1)"
    if let cached = wallpaperFileCache, cached.key == key { return cached.lum }
    let lum = vals?.isDirectory == true ? nil : Wallpaper.luminance(ofFile: url)
    wallpaperFileCache = (key, lum)  // negatives cache too — no per-poll decode
    return lum
  }

  /// Adopt a fresh luminance and force a redraw of the pill fill. Spät
  /// eintreffende Werte (laufende Capture wurde während AN gestartet, der
  /// Toggle ging zwischenzeitlich auf AUS) werden verworfen — AUS hält keine
  /// Wallpaper-Luminanz vor.
  private func applyWallpaperLum(_ lum: Double?) {
    guard autoAdaptEnabled, lum != wallpaperLum else { return }
    wallpaperLum = lum
    lastImageKey = ""  // fill may change with it — redraw on the next line
    refresh()
  }

  /// Der Nutzer hat „Automatische Anpassung an Hintergrundfarbe" umgelegt —
  /// sofort wirksam, ohne Neustart. AUS verwirft die gecachte Luminanz (die
  /// Pille fällt sichtbar auf das nil-Verhalten zurück); AN erzwingt beim
  /// nächsten Refresh sofortige Neu-Probe.
  private func autoAdaptSettingChanged(_ enabled: Bool) {
    if enabled {
      wallpaperPollAt = .distantPast
    } else {
      wallpaperLum = nil
    }
    lastImageKey = ""
    refresh()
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
