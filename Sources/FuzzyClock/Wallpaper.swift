import AppKit
import ImageIO
import ScreenCaptureKit

/// Ground truth for the desktop luminance behind the menu bar (11.12.).
/// Two sources, in order of politeness:
/// 1. File source: `desktopImageURL` decoded as a 16 px thumbnail — zero
///    permissions, but blind for folder shuffles (URL = folder) and dynamic
///    .heic wallpapers.
/// 2. ScreenCaptureKit strip sample of the rendered menu bar — the real
///    composited pixels (wallpaper + bar material), costs a one-time
///    Screen Recording TCC prompt. Own windows are excluded so the pill
///    never feeds its own pixels back (self-oscillation).
/// macOS has no public wallpaper-change event (Doku 11.12. verifiziert);
/// callers poll on their own cadence (see StatusController.pollSeconds).
@MainActor
enum Wallpaper {
  /// Mean WCAG luminance of an image file; nil for folders/unreadable files.
  static func luminance(ofFile url: URL) -> Double? {
    guard (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory != true else {
      return nil
    }
    let opts =
      [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 16,
        kCGImageSourceShouldCacheImmediately: true,
      ] as CFDictionary
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
      let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts)
    else { return nil }
    return luminance(of: img)
  }

  /// Mean WCAG luminance of a CGImage (RGBA8, sRGB).
  static func luminance(of img: CGImage) -> Double {
    let w = img.width
    let h = img.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    // Sicher: sRGB ist ein systemdefinierter Colorspace-Name, immer vorhanden.
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    guard
      let ctx = CGContext(
        data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return 0 }
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    var sum = 0.0
    for i in stride(from: 0, to: px.count, by: 4) {
      sum += FuzzyEngine.relativeLuminance(
        UserConfig.HexColor(
          red: Double(px[i]) / 255,
          green: Double(px[i + 1]) / 255,
          blue: Double(px[i + 2]) / 255))
    }
    return sum / Double(w * h)
  }

  /// Captured menu-bar strip of `screen` (top edge, bar height, own windows
  /// excluded). Throws on permission denial or capture failure.
  static func captureMenuBarStrip(on screen: NSScreen) async throws -> CGImage {
    let content = try await SCShareableContent.excludingDesktopWindows(
      false, onScreenWindowsOnly: true)
    let id = screen.fuzzyDisplayID
    guard
      let display = content.displays.first(where: { $0.displayID == id })
        ?? content.displays.first
    else { throw WallpaperError.displayNotFound }
    let mine = content.windows.filter { $0.owningApplication?.processID == getpid() }
    let filter = SCContentFilter(display: display, excludingWindows: mine)
    let barH = max(NSStatusBar.system.thickness, screen.frame.height - screen.visibleFrame.maxY)
    let scale = screen.backingScaleFactor
    let cfg = SCStreamConfiguration()
    // SCStreamDisplay.width/height sind Int-Punkte; sourceRect will CGFloat.
    let dispW = CGFloat(display.width)
    cfg.sourceRect = CGRect(x: 0, y: 0, width: dispW, height: barH)
    cfg.width = Int(dispW * scale)
    cfg.height = Int(barH * scale)
    cfg.showsCursor = false
    return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg)
  }

  /// Convenience for the polling path: nil instead of throw (permission not
  /// granted yet, capture hiccup) — caller keeps its last known value.
  static func menuBarStripLuminance(on screen: NSScreen) async -> Double? {
    do {
      return luminance(of: try await captureMenuBarStrip(on: screen))
    } catch {
      FileHandle.standardError.write(
        Data("wallpaper strip sample failed: \((error as NSError).localizedDescription)\n".utf8))
      return nil
    }
  }
}

private enum WallpaperError: Error { case displayNotFound }

extension NSScreen {
  /// CGDirectDisplayID of this screen (documented deviceDescription key).
  fileprivate var fuzzyDisplayID: CGDirectDisplayID {
    (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
  }
}
