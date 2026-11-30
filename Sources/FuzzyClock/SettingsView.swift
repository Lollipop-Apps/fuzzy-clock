import SwiftUI
import AppKit
import ServiceManagement

struct SettingsView: View {
    @ObservedObject private var store = ConfigStore.shared

    var body: some View {
        TabView {
            GeneralTab()
                .tabItem { Label(L10n.t("tab_general", store.activeLanguage), systemImage: "gearshape") }
            HoursTab()
                .tabItem { Label(L10n.t("tab_hours", store.activeLanguage), systemImage: "1.circle") }
            MinutesTab()
                .tabItem { Label(L10n.t("tab_minutes", store.activeLanguage), systemImage: "5.circle") }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                Text(L10n.t("language_auto", lang)).tag(nil as String?)
                ForEach(store.availableLanguages, id: \.self) { lang in
                    Text(lang).tag(lang as String?)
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

    private var languageBinding: Binding<String?> {
        Binding(
            get: { store.user.languageOverride },
            set: { newValue in
                if let lang = newValue {
                    store.setLanguage(lang)
                } else {
                    store.user.languageOverride = nil
                    let auto = Locale.current.language.languageCode?.identifier ?? "en"
                    if store.availableLanguages.contains(auto) { store.setLanguage(auto) }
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

// MARK: - Stunden

private struct HoursTab: View {
    @ObservedObject private var store = ConfigStore.shared

    private var lang: String { store.activeLanguage }

    var body: some View {
        Form {
            Section(L10n.t("hours_section", lang)) {
                ForEach(store.active.hourWords.indices, id: \.self) { i in
                    TextField(String(format: L10n.t("hour_label", lang), i + 1),
                              text: $store.active.hourWords[i])
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: fieldMaxWidth)
                }
            }
        }
        .formStyle(.grouped)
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
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if !store.presetNames.isEmpty {
                    Text(L10n.t("presets", lang)).foregroundStyle(.secondary)
                    ForEach(store.presetNames, id: \.self) { name in
                        Button(name) { store.applyPreset(name) }
                    }
                }
                Spacer()
                Button(L10n.t("reset", lang)) { store.resetLanguage() }
            }

            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach($store.active.slots) { $slot in
                        HStack(spacing: 10) {
                            Text(String(format: ":%02d", slot.minutes))
                                .font(.body.monospacedDigit())
                                .frame(width: 34, alignment: .leading)
                            TextField(L10n.t("template_placeholder", lang), text: $slot.template)
                                .textFieldStyle(.roundedBorder)
                                .frame(maxWidth: fieldMaxWidth)
                            HStack(spacing: 12) {
                                RadioRow(title: L10n.t("hour_current", lang),
                                         selected: slot.hourRef == .current) {
                                    slot.hourRef = .current
                                }
                                RadioRow(title: L10n.t("hour_next", lang),
                                         selected: slot.hourRef == .next) {
                                    slot.hourRef = .next
                                }
                            }
                            .fixedSize()
                        }
                    }
                }
                .padding(.trailing, 8)
            }
        }
        .padding(.top, 4)
    }
}
