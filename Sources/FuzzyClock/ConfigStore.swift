import Foundation

/// Loads language resources from the bundle, layers user edits from
/// UserDefaults on top, and persists everything back. MainActor-only.
@MainActor
final class ConfigStore: ObservableObject {
    @MainActor static let shared = ConfigStore()

    private static let defaultsKey = "fuzzyclock.userconfig.v1"

    @Published var user: UserConfig { didSet { persist() } }
    /// The working copy for the currently active language (what the UI edits).
    @Published var active: LanguageConfig { didSet { publishActive() } }
    @Published var availableLanguages: [String] = []

    private init() {
        let data = (try? JSONDecoder().decode(UserConfig.self,
            from: UserDefaults.standard.data(forKey: Self.defaultsKey) ?? Data())) ?? UserConfig()
        let langs = Self.scanLanguages()
        let lang = data.languageOverride.flatMap { langs.contains($0) ? $0 : nil }
            ?? Locale.current.language.languageCode?.identifier ?? "en"
        let chosen = langs.contains(lang) ? lang : (langs.first ?? "en")
        user = data
        active = Self.loadResource(chosen) ?? LanguageConfig(language: chosen, hourWords: [], slots: [])
        availableLanguages = langs
    }

    // MARK: - Resource loading

    nonisolated static func scanLanguages() -> [String] {
        let urls = Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        return urls.compactMap { url in
            let name = url.deletingPathExtension().lastPathComponent
            guard name.hasPrefix("fuzzy.") else { return nil }
            return String(name.dropFirst("fuzzy.".count))
        }.sorted()
    }

    nonisolated static func loadResource(_ language: String) -> LanguageConfig? {
        guard let url = Bundle.module.url(forResource: "fuzzy.\(language)", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(LanguageConfig.self, from: data)
        else { return nil }
        return config
    }

    // MARK: - Active language

    var activeLanguage: String { active.language }

    var presetNames: [String] {
        (active.presets?.keys.sorted()) ?? []
    }

    func setLanguage(_ language: String) {
        user.languageOverride = language
        active = user.overrides[language] ?? Self.loadResource(language) ?? active
    }

    func applyPreset(_ name: String) {
        guard let slots = active.presets?[name] else { return }
        active.slots = slots
    }

    /// Drop user edits for the active language, fall back to the resource file.
    func resetLanguage() {
        user.overrides[active.language] = nil
        active = Self.loadResource(active.language) ?? active
    }

    private func publishActive() {
        user.overrides[active.language] = active
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }
}
