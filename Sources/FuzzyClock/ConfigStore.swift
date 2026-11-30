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

    /// Bundle candidates: SPM's Bundle.module, the resource bundle next to the
    /// executable (covers the standalone .build/debug copy and ad-hoc runs),
    /// and the one inside a real .app's Contents/Resources (see make-app.sh).
    nonisolated private static var searchBundles: [Bundle] {
        var candidates: [URL] = []
        if let exe = Bundle.main.executableURL {
            candidates.append(exe.deletingLastPathComponent()
                .appendingPathComponent("FuzzyClock_FuzzyClock.bundle"))
        }
        if let res = Bundle.main.resourceURL {
            candidates.append(res
                .appendingPathComponent("FuzzyClock_FuzzyClock.bundle"))
        }
        var bundles: [Bundle] = [.module]
        for candidate in candidates where FileManager.default.fileExists(atPath: candidate.path) {
            if let b = Bundle(url: candidate) {
                bundles.append(b)
            }
        }
        return bundles
    }

    /// `.copy("Resources")` nests one level deep (Contents/Resources/Resources/),
    /// so every lookup checks the bundle root AND the "Resources" subdirectory.
    nonisolated private static let subdirectories: [String?] = [nil, "Resources"]

    nonisolated static func scanLanguages() -> [String] {
        var found: Set<String> = []
        for bundle in searchBundles {
            for sub in subdirectories {
                for url in bundle.urls(forResourcesWithExtension: "json", subdirectory: sub) ?? [] {
                    let name = url.deletingPathExtension().lastPathComponent
                    if name.hasPrefix("fuzzy.") {
                        found.insert(String(name.dropFirst("fuzzy.".count)))
                    }
                }
            }
        }
        return found.sorted()
    }

    nonisolated static func loadResource(_ language: String) -> LanguageConfig? {
        for bundle in searchBundles {
            for sub in subdirectories {
                guard let url = bundle.url(forResource: "fuzzy.\(language)",
                                           withExtension: "json", subdirectory: sub),
                      let data = try? Data(contentsOf: url),
                      let config = try? JSONDecoder().decode(LanguageConfig.self, from: data)
                else { continue }
                return config
            }
        }
        return nil
    }

    // MARK: - Active language

    var activeLanguage: String { active.language }

    var presetNames: [String] {
        (active.presets?.keys.sorted()) ?? []
    }

    /// True while CODE assigns `active` (language switch, reset). Without it the
    /// didSet snapshot would pin every pristine resource file as a user override
    /// — freezing the shipped JSON forever and breaking "Zurücksetzen".
    private var applyingProgrammatically = false

    func setLanguage(_ language: String) {
        user.languageOverride = language
        applyingProgrammatically = true
        active = user.overrides[language] ?? Self.loadResource(language) ?? active
        applyingProgrammatically = false
    }

    func applyPreset(_ name: String) {
        guard let slots = active.presets?[name] else { return }
        active.slots = slots
    }

    /// Drop user edits for the active language, fall back to the resource file.
    func resetLanguage() {
        user.overrides[active.language] = nil
        applyingProgrammatically = true
        active = Self.loadResource(active.language) ?? active
        applyingProgrammatically = false
    }

    private func publishActive() {
        guard !applyingProgrammatically else { return }
        user.overrides[active.language] = active
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }
}
