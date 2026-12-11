import AppKit
import SwiftUI

/// Classic AppKit lifecycle — deliberately NO SwiftUI `Settings` scene:
/// it would register a second (phantom) settings window that competes with
/// StatusController's real NSWindow (macOS 27 shows it as an extra "general"
/// window in the window server list).
@main
struct FuzzyClockApp {
  @MainActor
  static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    if CommandLine.arguments.contains("--selftest") {
      AppDelegate.selfTest()
      exit(0)
    }
    AppDelegate.pendingRenderPath = Self.argumentValue("--render-settings")
    AppDelegate.pendingRenderPopupPath = Self.argumentValue("--render-popup")
    AppDelegate.pendingIconProbePath = Self.argumentValue("--icon-probe")
    AppDelegate.pendingWallpaperProbePath = Self.argumentValue("--wallpaper-probe")
    app.setActivationPolicy(.accessory)  // menu bar only, no Dock icon
    app.run()
  }

  private static func argumentValue(_ name: String) -> String? {
    guard let arg = CommandLine.arguments.first(where: { $0.hasPrefix(name + "=") }) else {
      return nil
    }
    return String(arg.dropFirst(name.count + 1))
  }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var controller: StatusController?
  static var pendingRenderPath: String?
  static var pendingRenderPopupPath: String?
  static var pendingIconProbePath: String?
  static var pendingWallpaperProbePath: String?

  func applicationDidFinishLaunching(_ notification: Notification) {
    if let path = Self.pendingWallpaperProbePath {
      // Test hook (11.12.): one ScreenCaptureKit strip sample of the menu bar
      // (proves Screen Recording TCC + luminance pipeline), saves a PNG, exits.
      Task { @MainActor in
        guard let screen = NSScreen.main ?? NSScreen.screens.first else {
          print("wallpaper probe: kein Screen")
          exit(1)
        }
        do {
          let img = try await Wallpaper.captureMenuBarStrip(on: screen)
          let lum = Wallpaper.luminance(of: img)
          let rep = NSBitmapImageRep(cgImage: img)
          try? rep.representation(using: .png, properties: [:])?
            .write(to: URL(fileURLWithPath: path))
          print(
            "wallpaper probe: screen=\(screen.localizedName) strip=\(img.width)x\(img.height)px lum=\(String(format: "%.4f", lum)) png=\(path)"
          )
        } catch {
          print("wallpaper probe: FEHLER \(error.localizedDescription)")
          print(
            "→ Screen-Aufnahme-Berechtigung nötig: Systemeinstellungen → Datenschutz → Bildschirmaufnahme"
          )
        }
        exit(0)
      }
      return
    }
    if let path = Self.pendingIconProbePath {
      // Render the bundle icon from Assets.car in both luminosity variants.
      Self.renderIconProbe(to: path)
      exit(0)
    }
    if let path = Self.pendingRenderPopupPath {
      // Issue #24 hook: the popup lives in a menu — this renders it headless.
      DispatchQueue.main.async {
        Self.renderPopup(to: path)
        exit(0)
      }
      return
    }
    if let path = Self.pendingRenderPath {
      // One loop pass lets SwiftUI settle layout, then draw and leave.
      DispatchQueue.main.async {
        Self.renderSettings(to: path)
        exit(0)
      }
      return
    }
    controller = StatusController(store: .shared)
    if CommandLine.arguments.contains("--settings") { controller?.showSettings() }
  }

  /// Offscreen render of the settings window into a PNG (2x). Works without
  /// a screen (locked display, CI) — draws the view tree into a bitmap rep.
  /// Tab selectable via `--settings-tab=general|hours|minutes|support`.
  static func renderSettings(to path: String) {
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 800, height: 560),
      styleMask: [.titled, .closable], backing: .buffered, defer: false)
    window.contentView = NSHostingView(rootView: SettingsView())
    window.layoutIfNeeded()
    guard let content = window.contentView else { return }
    renderOffscreen(content, to: path)
  }

  /// Test hook (Issue #24): the calendar popup only exists while the menu is
  /// open — this renders it headless at its natural size.
  static func renderPopup(to path: String) {
    let host = NSHostingView(rootView: CalendarPopupView())
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    renderOffscreen(host, to: path)
  }

  /// Shared offscreen draw at 2x. Paints the window background color first:
  /// transparent pixels would read as white in viewers and hide the real
  /// dark-mode appearance.
  private static func renderOffscreen(_ content: NSView, to path: String) {
    let scale: CGFloat = 2
    guard
      let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(content.bounds.width * scale),
        pixelsHigh: Int(content.bounds.height * scale),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
    else { return }
    rep.size = content.bounds.size
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    NSColor.windowBackgroundColor.setFill()
    NSBezierPath(rect: content.bounds).fill()
    content.displayIgnoringOpacity(content.bounds, in: ctx)
    NSGraphicsContext.restoreGraphicsState()
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
  }

  /// Test hook: rendert das Bundle-App-Icon (aus Assets.car) je einmal im
  /// Aqua- und im DarkAqua-Kontext in eine PNG — beweist, dass beide
  /// Luminosity-Varianten ausgeliefert werden und das System wählt.
  static func renderIconProbe(to path: String) {
    // NSImage.applicationIconName wuerde ueber CFBundleIconFile aufs
    // Appearance-blinde .icns fallen — der car-Pfad laeuft ueber den Namen.
    guard
      let icon = NSImage(named: NSImage.Name("AppIcon"))
        ?? NSImage(named: NSImage.applicationIconName)
    else {
      print("icon probe: kein App-Icon im Bundle")
      return
    }
    let side: CGFloat = 256
    let pad: CGFloat = 16
    let scale: CGFloat = 2
    let logicalW = side * 2 + pad * 3
    let logicalH = side + pad * 2
    guard
      let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(logicalW * scale), pixelsHigh: Int(logicalH * scale),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
    else { return }
    rep.size = NSSize(width: logicalW, height: logicalH)
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    let variants: [(NSAppearance.Name, CGFloat, NSColor)] = [
      (.aqua, pad, NSColor(white: 0.92, alpha: 1)),
      (.darkAqua, pad * 2 + side, NSColor(white: 0.12, alpha: 1)),
    ]
    for (name, x, bg) in variants {
      guard let appearance = NSAppearance(named: name) else { continue }
      appearance.performAsCurrentDrawingAppearance {
        bg.setFill()
        NSBezierPath(
          rect: NSRect(x: x - pad, y: 0, width: side + pad * 2, height: logicalH)
        ).fill()
        icon.draw(in: NSRect(x: x, y: pad, width: side, height: side))
      }
    }
    NSGraphicsContext.restoreGraphicsState()
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    print("icon probe geschrieben: \(path)")
  }

  /// Proves that bundle resources and the engine work in the real runtime.
  /// Prints to stdout and exits; used by CI and by `FuzzyClock --selftest`.
  static func selfTest() {
    let langs = ConfigStore.scanLanguages()
    print("languages: \(langs)")
    print("user dir: \(ConfigStore.userDir.path)")
    guard let de = ConfigStore.loadResource("de") else {
      print("RESOURCE LOAD FAILED: fuzzy.de.json not found in bundle")
      return
    }
    print(
      "hourWords: \(de.hourWords.count), slots: \(de.slots.count), presets: \(de.presets?.keys.sorted() ?? [])"
    )
    // Issue #24: prove the Support QR shipped inside THIS bundle layout.
    print(
      "support qr: \(AppResources.url(resource: "bmc_qr", ext: "png") != nil ? "found" : "MISSING")"
    )
    let cal = Calendar(identifier: .gregorian)
    // Sicher: literale, valide Datums-Komponenten können nicht zu nil führen.
    let probe = cal.date(
      from: DateComponents(year: 2026, month: 11, day: 27, hour: 20, minute: 15))!
    print("probe 20:15 West: \(FuzzyEngine.text(for: probe, config: de, calendar: cal))")
    var ost = de
    ost.slots = de.presets?["Ost"] ?? de.slots
    print("probe 20:15 Ost:  \(FuzzyEngine.text(for: probe, config: ost, calendar: cal))")
    print("selftest \(de.hourWords.count == 12 && de.slots.count == 12 ? "OK" : "INCOMPLETE")")
  }
}
