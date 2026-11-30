import SwiftUI
import AppKit
import ServiceManagement

struct SettingsView: View {
    @ObservedObject private var store = ConfigStore.shared

    enum Tab: Hashable { case general, hours, minutes }
    @State private var tab: Tab = SettingsView.initialTab()

    var body: some View {
        TabView(selection: $tab) {
            GeneralTab()
                .tabItem { Label(L10n.t("tab_general", store.activeLanguage), systemImage: "gearshape") }
                .tag(Tab.general)
            HoursTab()
                .tabItem { Label(L10n.t("tab_hours", store.activeLanguage), systemImage: "1.circle") }
                .tag(Tab.hours)
            MinutesTab()
                .tabItem { Label(L10n.t("tab_minutes", store.activeLanguage), systemImage: "5.circle") }
                .tag(Tab.minutes)
        }
        // No outer padding: every tab is a grouped Form with its own insets,
        // so all three share identical margins.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Test hook: `FuzzyClock --settings --settings-tab=minutes` opens that tab
    /// directly (lets headless checks screenshot each tab without clicking).
    private static func initialTab() -> Tab {
        let arg = CommandLine.arguments.first { $0.hasPrefix("--settings-tab=") }?
            .replacingOccurrences(of: "--settings-tab=", with: "")
        switch arg {
        case "hours": return .hours
        case "minutes": return .minutes
        default: return .general
        }
    }
}

/// Issue #3: text fields take ~half the window width, not the full row.
private let fieldMaxWidth: CGFloat = 270

// MARK: - Allgemein

private struct GeneralTab: View {
    @ObservedObject private var store = ConfigStore.shared
    @State private var autostartError: String?

    private var lang: String { store.activeLanguage }

    private var autostartAvailable: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    var body: some View {
        Form {
            Picker(L10n.t("language", lang), selection: languageBinding) {
                Text(L10n.t("language_auto", lang)).tag("")
                ForEach(store.availableLanguages, id: \.self) { lang in
                    Text(lang).tag(lang)
                }
            }

            ColorPicker(L10n.t("color_left", lang), selection: colorBinding(\.colorStart), supportsOpacity: false)
            ColorPicker(L10n.t("color_right", lang), selection: colorBinding(\.colorEnd), supportsOpacity: false)

            Toggle(L10n.t("autostart", lang), isOn: autostartBinding)
            if !autostartAvailable {
                Text(L10n.t("autostart_hint", lang))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let autostartError {
                Text(autostartError).font(.caption).foregroundStyle(.red)
            }

            Section {
                Toggle(L10n.t("system_clock_dial", lang), isOn: dialBinding)
                Button(L10n.t("system_clock_open_settings", lang)) { SystemClock.openClockSettings() }
            } header: {
                Text(L10n.t("system_clock_section", lang))
            } footer: {
                Text(L10n.t("system_clock_info", lang))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var dialBinding: Binding<Bool> {
        Binding(get: { SystemClock.isDialMode },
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

    private func colorBinding(_ keyPath: WritableKeyPath<UserConfig, UserConfig.HexColor>) -> Binding<Color> {
        Binding(
            get: {
                let h = store.user[keyPath: keyPath]
                return Color(.sRGB, red: h.red, green: h.green, blue: h.blue)
            },
            set: { newColor in
                guard let ns = NSColor(newColor).usingColorSpace(.sRGB) else { return }
                store.user[keyPath: keyPath] = UserConfig.HexColor(
                    red: Double(ns.redComponent),
                    green: Double(ns.greenComponent),
                    blue: Double(ns.blueComponent))
            })
    }

    private var autostartBinding: Binding<Bool> {
        Binding(
            get: { SMAppService.mainApp.status == .enabled },
            set: { enable in
                do {
                    if enable { try SMAppService.mainApp.register() }
                    else { try SMAppService.mainApp.unregister() }
                    autostartError = nil
                } catch {
                    autostartError = error.localizedDescription
                }
            })
    }
}

// MARK: - Card primitives
//
// Grouped Forms on macOS 26/27 re-lay-out TextFields into their own trailing
// column (width and alignment of .frame() are ignored → jagged edges). For the
// two list tabs we therefore draw the grouped look ourselves: section header +
// rounded secondary-background card with fixed-width columns. Deterministic.

private struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.background.secondary))
    }
}

private struct SectionHeader: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ListScroll<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) { content }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private func rowDivider() -> some View {
    Divider().padding(.leading, 44)
}

// MARK: - Stunden

private struct HoursTab: View {
    @ObservedObject private var store = ConfigStore.shared

    private var lang: String { store.activeLanguage }

    var body: some View {
        ListScroll {
            SectionHeader(text: L10n.t("hours_section", lang))
            Card {
                ForEach(Array(store.active.hourWords.enumerated()), id: \.offset) { i, _ in
                    HStack(spacing: 10) {
                        Text(String(format: L10n.t("hour_label", lang), i + 1))
                            .frame(width: 84, alignment: .leading)
                        TextField("", text: $store.active.hourWords[i])
                            .textFieldStyle(.roundedBorder)
                            .frame(width: fieldMaxWidth)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 7)
                    if i < store.active.hourWords.count - 1 { rowDivider() }
                }
            }
        }
    }
}

// MARK: - Minuten

/// Issue #3: radio pair side by side — SwiftUI's .radioGroup is vertical-only
/// on macOS, so render the pair manually (native-looking glyph, plain button).
private struct RadioRow: View {
    let title: String
    let selected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 4) {
                Image(systemName: selected ? "smallcircle.filled.circle" : "circle")
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                Text(title)
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct MinutesTab: View {
    @ObservedObject private var store = ConfigStore.shared

    private var lang: String { store.activeLanguage }

    var body: some View {
        ListScroll {
            HStack(spacing: 10) {
                if !store.presetNames.isEmpty {
                    Text(L10n.t("presets", lang))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(store.presetNames, id: \.self) { name in
                        Button(name) { store.applyPreset(name) }
                    }
                }
                Spacer()
                Button(L10n.t("reset", lang)) { store.resetLanguage() }
            }
            Card {
                ForEach(Array(store.active.slots.enumerated()), id: \.offset) { idx, _ in
                    HStack(spacing: 10) {
                        Text(String(format: ":%02d", store.active.slots[idx].minutes))
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .leading)
                        TextField("", text: $store.active.slots[idx].template,
                                  prompt: Text(L10n.t("template_placeholder", lang)))
                            .textFieldStyle(.roundedBorder)
                            .frame(width: fieldMaxWidth)
                        Spacer(minLength: 8)
                        HStack(spacing: 12) {
                            RadioRow(title: L10n.t("hour_current", lang),
                                     selected: store.active.slots[idx].hourRef == .current) {
                                store.active.slots[idx].hourRef = .current
                            }
                            RadioRow(title: L10n.t("hour_next", lang),
                                     selected: store.active.slots[idx].hourRef == .next) {
                                store.active.slots[idx].hourRef = .next
                            }
                        }
                        .fixedSize()
                    }
                    .padding(.vertical, 7)
                    if idx < store.active.slots.count - 1 { rowDivider() }
                }
            }
        }
    }
}
