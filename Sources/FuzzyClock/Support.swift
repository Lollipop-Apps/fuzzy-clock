import AppKit
import SwiftUI

/// Support section (Issue #24): Buy Me a Coffee link, support e-mail and the
/// QR code — shown as the footer at the very bottom of the calendar popup and
/// as its own section in the settings sidebar.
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

/// Compact footer for the calendar popup: small scannable QR plus the two
/// links. Lives inside the disabled menu-item view — clicks land on these
/// buttons (the item's disabled state only suppresses menu-level actions).
struct SupportFooter: View {
  @ObservedObject private var store = ConfigStore.shared

  private var lang: String { store.activeLanguage }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Divider()
      HStack(alignment: .center, spacing: 10) {
        if let qr = Support.qrImage {
          Image(nsImage: qr)
            .resizable()
            .interpolation(.none)
            .frame(width: 54, height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        VStack(alignment: .leading, spacing: 2) {
          Text(L10n.t("support_teaser", lang))
            .font(.caption)
            .foregroundStyle(.secondary)
          Button(L10n.t("support_bmc", lang)) { Support.openBuyMeACoffee() }
            .buttonStyle(.link)
            .font(.caption)
          Button(Support.email) { Support.openEmail() }
            .buttonStyle(.link)
            .font(.caption)
        }
      }
    }
  }
}
