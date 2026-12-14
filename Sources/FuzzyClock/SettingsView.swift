import AppKit
import ServiceManagement
import SwiftUI

/// Settings window in system-settings style (redesign request 07.12., after a
/// Vorsaint screenshot): sidebar navigation instead of tabs, a centered
/// responsive detail column, a 0 / +1 h switch instead of the radio pair for
/// the hour reference, and colour swatches that open the shared NSColorPanel
/// right at the clicked swatch.
struct SettingsView: View {
  @ObservedObject private var store = ConfigStore.shared

  enum SettingsSection: String, Hashable, CaseIterable {
    case general
    case hours
    case minutes
    case support
  }

  @State private var section: SettingsSection = SettingsView.initialSection()

  private var lang: String { store.activeLanguage }

  var body: some View {
    NavigationSplitView {
      List(selection: $section) {
        Section(header: Text(L10n.t("sidebar_basics", lang))) {
          sidebarRow(.general, title: L10n.t("tab_general", lang), icon: "gearshape")
        }
        Section(header: Text(L10n.t("sidebar_words", lang))) {
          sidebarRow(.hours, title: L10n.t("tab_hours", lang), icon: "clock")
          sidebarRow(.minutes, title: L10n.t("tab_minutes", lang), icon: "timer")
        }
        // Issue #24: support is its own section, deliberately not buried in Allgemein.
        Section {
          sidebarRow(.support, title: L10n.t("support_section", lang), icon: "heart")
        }
      }
      .navigationSplitViewColumnWidth(min: 190, ideal: 215, max: 250)
    } detail: {
      detail
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func sidebarRow(_ target: SettingsSection, title: String, icon: String) -> some View {
    Label(title, systemImage: icon).tag(target)
  }

  @ViewBuilder
  private var detail: some View {
    switch section {
    case .general: GeneralPane()
    case .hours: HoursPane()
    case .minutes: MinutesPane()
    case .support: SupportPane()
    }
  }

  /// Test hook: `FuzzyClock --settings --settings-tab=minutes` opens that
  /// section directly (lets headless checks screenshot each pane without
  /// clicking). Argument name kept from the old tab layout.
  private static func initialSection() -> SettingsSection {
    let arg = CommandLine.arguments.first { $0.hasPrefix("--settings-tab=") }?
      .replacingOccurrences(of: "--settings-tab=", with: "")
    switch arg {
    case "hours": return .hours
    case "minutes": return .minutes
    case "support": return .support
    default: return .general
    }
  }
}

// MARK: - Layout primitives
//
// Grouped Forms on macOS 26/27 re-lay-out TextFields into their own trailing
// column (width and alignment of .frame() are ignored → jagged edges), so the
// grouped look is drawn by hand: section header + rounded card with rows,
// dividers inset like the system settings.

/// One pane: scrollable, title + subtitle, content centered in a readable
/// column that still reflows with the window width.
private struct Pane<Content: View>: View {
  let title: String
  let subtitle: String
  @ViewBuilder var content: Content

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(.largeTitle.weight(.bold))
          Text(subtitle)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        content
      }
      .frame(maxWidth: 660)
      .frame(maxWidth: .infinity)
      .padding(24)
    }
  }
}

private struct Card<Content: View>: View {
  @ViewBuilder var content: Content

  var body: some View {
    VStack(spacing: 0) { content }
      .padding(.horizontal, 14)
      .frame(maxWidth: .infinity)
      .background(
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .fill(.background.secondary))
  }
}

private struct SectionHeader: View {
  let text: String

  var body: some View {
    Text(text)
      .font(.headline)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Label left, control right — the system-settings row.
private struct SettingRow<Control: View>: View {
  let title: String
  @ViewBuilder var control: Control

  var body: some View {
    HStack(spacing: 12) {
      Text(title)
      Spacer(minLength: 16)
      control
    }
    .padding(.vertical, 9)
  }
}

private func rowDivider() -> some View {
  Divider().padding(.leading, 14)
}

// MARK: - Allgemein

private struct GeneralPane: View {
  @ObservedObject private var store = ConfigStore.shared
  @State private var autostartError: String?

  private var lang: String { store.activeLanguage }

  private var autostartAvailable: Bool {
    Bundle.main.bundleURL.pathExtension == "app"
  }

  var body: some View {
    Pane(
      title: L10n.t("tab_general", lang),
      subtitle: L10n.t("general_subtitle", lang)
    ) {
      SectionHeader(text: L10n.t("appearance_section", lang))
      Card {
        SettingRow(title: L10n.t("language", lang)) {
          Picker("", selection: languageBinding) {
            Text(L10n.t("language_auto", lang)).tag("")
            ForEach(store.availableLanguages, id: \.self) { language in
              Text(language).tag(language)
            }
          }
          .labelsHidden()
          .fixedSize()
        }
        rowDivider()
        SettingRow(title: L10n.t("color_left", lang)) {
          ColorSwatch(keyPath: \.colorStart)
        }
        rowDivider()
        SettingRow(title: L10n.t("color_right", lang)) {
          ColorSwatch(keyPath: \.colorEnd)
        }
        rowDivider()
        SettingRow(title: L10n.t("auto_adapt", lang)) {
          Toggle("", isOn: $store.user.autoAdaptBackground)
            .labelsHidden()
            .toggleStyle(.switch)
        }
        rowDivider()
        SettingRow(title: L10n.t("autostart", lang)) {
          Toggle("", isOn: autostartBinding)
            .labelsHidden()
            .toggleStyle(.switch)
            .disabled(!autostartAvailable)
        }
      }
      if !autostartAvailable {
        Text(L10n.t("autostart_hint", lang))
          .font(.caption).foregroundStyle(.secondary)
      }
      if let autostartError {
        Text(autostartError).font(.caption).foregroundStyle(.red)
      }

      SectionHeader(text: L10n.t("system_clock_section", lang))
      Card {
        SettingRow(title: L10n.t("system_clock_dial", lang)) {
          Toggle("", isOn: dialBinding)
            .labelsHidden()
            .toggleStyle(.switch)
        }
        rowDivider()
        HStack {
          Button(L10n.t("system_clock_open_settings", lang)) { SystemClock.openClockSettings() }
          Spacer(minLength: 0)
        }
        .padding(.vertical, 9)
      }
      Text(L10n.t("system_clock_info", lang))
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  private var dialBinding: Binding<Bool> {
    Binding(
      get: { SystemClock.isDialMode },
      set: { SystemClock.setDialMode($0) })
  }

  /// Non-optional sentinel binding: the optional-tag Picker occasionally
  /// fires a spurious set on first render, which used to silently replace
  /// the user's language pin with the system language. With a "" sentinel
  /// and the no-op guard, spurious writes carry the current value and die.
  private var languageBinding: Binding<String> {
    Binding(
      get: { store.user.languageOverride ?? "" },
      set: { newValue in
        guard newValue != (store.user.languageOverride ?? "") else { return }
        if newValue.isEmpty {
          store.user.languageOverride = nil
          let auto = Locale.current.language.languageCode?.identifier ?? "en"
          store.applyLanguage(store.availableLanguages.contains(auto) ? auto : store.activeLanguage)
        } else {
          store.setLanguage(newValue)
        }
      })
  }

  private var autostartBinding: Binding<Bool> {
    Binding(
      get: { SMAppService.mainApp.status == .enabled },
      set: { enable in
        do {
          if enable {
            try SMAppService.mainApp.register()
          } else {
            try SMAppService.mainApp.unregister()
          }
          autostartError = nil
        } catch {
          autostartError = error.localizedDescription
        }
      })
  }
}

// MARK: - Colour swatch (panel anchored at the swatch)

/// Pill-shaped swatch like the system settings' colour rows. Clicking opens
/// the shared NSColorPanel directly beside the pill — SwiftUI's ColorPicker
/// offers no anchor control, so the panel is positioned manually.
private struct ColorSwatch: View {
  @ObservedObject private var store = ConfigStore.shared
  let keyPath: WritableKeyPath<UserConfig, UserConfig.HexColor>
  @State private var anchorView: NSView?

  private var swatchColor: Color {
    let h = store.user[keyPath: keyPath]
    return Color(.sRGB, red: h.red, green: h.green, blue: h.blue)
  }

  var body: some View {
    Capsule(style: .continuous)
      .fill(swatchColor)
      .overlay(
        Capsule(style: .continuous)
          .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
      )
      .frame(width: 46, height: 22)
      .background(ViewAnchorProbe { view in anchorView = view })
      .contentShape(Capsule())
      .onTapGesture { openPanel() }
      .accessibilityAddTraits(.isButton)
  }

  private func openPanel() {
    let h = store.user[keyPath: keyPath]
    ColorPanelController.shared.open(
      anchor: anchorView,
      initial: NSColor(srgbRed: h.red, green: h.green, blue: h.blue, alpha: 1)
    ) { [store] newColor in
      guard let srgb = newColor.usingColorSpace(.sRGB) else { return }
      store.user[keyPath: keyPath] = UserConfig.HexColor(
        red: Double(srgb.redComponent),
        green: Double(srgb.greenComponent),
        blue: Double(srgb.blueComponent))
    }
  }
}

/// Routes the shared NSColorPanel: anchors it under the clicked swatch and
/// forwards live colour changes to the currently active target.
@MainActor
final class ColorPanelController {
  static let shared = ColorPanelController()

  private var onChange: (@MainActor (NSColor) -> Void)?
  private var observer: NSObjectProtocol?
  private var closeOnResignObserver: NSObjectProtocol?

  private init() {}

  func open(
    anchor: NSView?,
    initial: NSColor,
    onChange: @escaping @MainActor (NSColor) -> Void
  ) {
    self.onChange = onChange
    let panel = NSColorPanel.shared
    panel.showsAlpha = false
    panel.isContinuous = true
    panel.color = initial
    startObservingIfNeeded()
    closeOnFocusLossIfNeeded()
    if let anchor, let frame = anchoredFrame(for: anchor, panelSize: panel.frame.size) {
      panel.setFrame(frame, display: true)
    }
    panel.makeKeyAndOrderFront(nil)
  }

  /// Colors apply live (isContinuous), so there is nothing to confirm — the
  /// panel may vanish the moment it loses focus (Thomas 07.12.: closing must
  /// be trivial). The red close button and ⌘W still work as always; the
  /// eyedropper samples via its own mouse tracking and keeps the panel key.
  private func closeOnFocusLossIfNeeded() {
    guard closeOnResignObserver == nil else { return }
    closeOnResignObserver = NotificationCenter.default.addObserver(
      forName: NSWindow.didResignKeyNotification,
      object: NSColorPanel.shared,
      queue: .main
    ) { _ in
      // queue: .main ⇒ already on the main thread.
      MainActor.assumeIsolated {
        NSColorPanel.shared.orderOut(nil)
      }
    }
  }

  private func startObservingIfNeeded() {
    guard observer == nil else { return }
    observer = NotificationCenter.default.addObserver(
      forName: NSColorPanel.colorDidChangeNotification,
      object: nil,
      queue: .main
    ) { _ in
      // queue: .main ⇒ the block already runs on the main thread.
      MainActor.assumeIsolated {
        ColorPanelController.shared.onChange?(NSColorPanel.shared.color)
      }
    }
  }

  /// Panel just below the swatch; flips above when the screen edge is near.
  private func anchoredFrame(for anchor: NSView, panelSize: NSSize) -> NSRect? {
    guard let window = anchor.window else { return nil }
    let screen = window.screen ?? NSScreen.main
    let anchorOnScreen = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
    let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    var origin = NSPoint(
      x: anchorOnScreen.minX,
      y: anchorOnScreen.minY - panelSize.height - 6)
    if origin.y < visible.minY {
      origin.y = anchorOnScreen.maxY + 6
    }
    origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - panelSize.width - 8)
    origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - panelSize.height - 8)
    return NSRect(origin: origin, size: panelSize)
  }
}

/// Reports its own NSView once it lives in a window — the anchor for the
/// swatch → screen-rect math. Zero visual footprint.
private struct ViewAnchorProbe: NSViewRepresentable {
  let onResolve: @MainActor (NSView) -> Void

  func makeNSView(context: Context) -> NSView {
    let view = Probe()
    view.onResolve = onResolve
    return view
  }

  func updateNSView(_ nsView: NSView, context: Context) {
    (nsView as? Probe)?.onResolve = onResolve
  }

  private final class Probe: NSView {
    var onResolve: (@MainActor (NSView) -> Void)?

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      guard window != nil, let onResolve else { return }
      // After the current update pass — resolving during it would mutate
      // SwiftUI state mid-layout.
      Task { @MainActor in onResolve(self) }
    }
  }
}

// MARK: - Stunden

private struct HoursPane: View {
  @ObservedObject private var store = ConfigStore.shared

  private var lang: String { store.activeLanguage }

  var body: some View {
    Pane(
      title: L10n.t("tab_hours", lang),
      subtitle: L10n.t("hours_section", lang)
    ) {
      Card {
        ForEach(Array(store.active.hourWords.enumerated()), id: \.offset) { i, _ in
          HStack(spacing: 12) {
            Text(String(format: L10n.t("hour_label", lang), i + 1))
              .frame(width: 84, alignment: .leading)
            TextField("", text: $store.active.hourWords[i])
              .textFieldStyle(.roundedBorder)
              .frame(minWidth: 150, maxWidth: .infinity)
          }
          .padding(.vertical, 7)
          if i < store.active.hourWords.count - 1 { rowDivider() }
        }
      }
    }
  }
}

// MARK: - Minuten

/// Two-state switch replacing the old radio pair: left = current hour ("0"),
/// right = next hour ("+1 h"). Thomas 07.12.: toggle, explicitly NOT a slider.
private struct HourOffsetToggle: View {
  @Binding var isNextHour: Bool
  let a11yLabel: String

  var body: some View {
    HStack(spacing: 6) {
      Text("0")
        .font(.caption)
        .foregroundStyle(.secondary)
      Toggle(a11yLabel, isOn: $isNextHour)
        .labelsHidden()
        .toggleStyle(.switch)
        .controlSize(.small)
      Text("+1 h")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .fixedSize()
  }
}

private struct MinutesPane: View {
  @ObservedObject private var store = ConfigStore.shared

  private var lang: String { store.activeLanguage }

  var body: some View {
    Pane(
      title: L10n.t("tab_minutes", lang),
      subtitle: L10n.t("minutes_subtitle", lang)
    ) {
      if !store.presetNames.isEmpty {
        HStack(spacing: 10) {
          Text(L10n.t("presets", lang))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
          ForEach(store.presetNames, id: \.self) { name in
            Button(name) { store.applyPreset(name) }
          }
          Spacer()
          Button(L10n.t("reset", lang)) { store.resetLanguage() }
        }
      }
      Card {
        ForEach(Array(store.active.slots.enumerated()), id: \.offset) { idx, _ in
          HStack(spacing: 12) {
            Text(String(format: ":%02d", store.active.slots[idx].minutes))
              .font(.body.monospacedDigit())
              .foregroundStyle(.secondary)
              .frame(width: 36, alignment: .leading)
            TextField(
              "", text: $store.active.slots[idx].template,
              prompt: Text(L10n.t("template_placeholder", lang))
            )
            .textFieldStyle(.roundedBorder)
            .frame(minWidth: 140, maxWidth: .infinity)
            HourOffsetToggle(
              isNextHour: hourRefBinding(idx),
              a11yLabel: L10n.t("hour_reference", lang)
            )
          }
          .padding(.vertical, 7)
          if idx < store.active.slots.count - 1 { rowDivider() }
        }
      }
    }
  }

  /// Switch ↔ HourRef: off = current hour, on = next hour.
  private func hourRefBinding(_ idx: Int) -> Binding<Bool> {
    Binding(
      get: { store.active.slots[idx].hourRef == .next },
      set: { store.active.slots[idx].hourRef = $0 ? .next : .current })
  }
}

// MARK: - Support

/// Issue #24: separate support section — Buy Me a Coffee, support e-mail and
/// the scannable QR code. Deliberately no settings here, so nothing to
/// persist; the pane only opens external targets.
private struct SupportPane: View {
  @ObservedObject private var store = ConfigStore.shared

  private var lang: String { store.activeLanguage }

  var body: some View {
    Pane(
      title: L10n.t("support_section", lang),
      subtitle: L10n.t("support_subtitle", lang)
    ) {
      Card {
        SettingRow(title: L10n.t("support_bmc_row", lang)) {
          Button(L10n.t("support_bmc", lang)) { Support.openBuyMeACoffee() }
        }
        rowDivider()
        SettingRow(title: L10n.t("support_email_row", lang)) {
          Button(Support.email) { Support.openEmail() }
        }
      }
      SectionHeader(text: L10n.t("support_qr", lang))
      Card {
        VStack(spacing: 12) {
          if let qr = Support.qrImage {
            Image(nsImage: qr)
              .resizable()
              .interpolation(.none)
              .frame(width: 200, height: 200)
              .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
          } else {
            // Only reachable with a broken bundle — say so instead of lying empty.
            Text(L10n.t("support_qr_missing", lang))
              .font(.callout)
              .foregroundStyle(.secondary)
          }
          Text(L10n.t("support_qr_caption", lang))
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
      }
    }
  }
}
