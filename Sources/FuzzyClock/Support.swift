import AppKit
import SwiftUI

/// Support section (Issue #24): Buy Me a Coffee link, support e-mail and the
/// QR code. Lives only in the settings sidebar section — the calendar popup
/// stays clean (Thomas, 08.12.: links in the popup are enough in settings).
enum Support {
  static let email = "info@lollipop-apps.de"
  /// Sicher: literale, valide URL.
  static let bmcURL = URL(string: "https://buymeacoffee.com/thomasmatzw")!

  static func openBuyMeACoffee() {
    NSWorkspace.shared.open(bmcURL)
  }

  static func openEmail() {
    // Sicher: mailto + literale Adresse ergeben eine valide URL.
    NSWorkspace.shared.open(URL(string: "mailto:\(email)")!)
  }

  /// QR PNG from the bundle resources (nil only if the bundle is broken).
  static var qrImage: NSImage? {
    guard let url = AppResources.url(resource: "bmc_qr", ext: "png") else { return nil }
    return NSImage(contentsOf: url)
  }
}
