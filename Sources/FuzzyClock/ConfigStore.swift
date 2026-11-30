import Foundation

/// Language VALUES live in JSON files, always:
///   1. ~/Library/Application Support/FuzzyClock/fuzzy.<lang>.json  (source of truth)
///   2. the JSON shipped inside the app bundle                      (fallback)
/// Editing the user JSON on disk is picked up by the 5-second tick — no rebuild.
/// Edits made in the settings UI are written back into that same file, so the
/// file and the UI can never disagree. Colors and the language pin stay in
/// UserDefaults: those are settings, not values. MainActor-only.
@MainActor
final class ConfigStore: ObservableObject {
    @MainActor static let shared = ConfigStore()

    private static let defaultsKey = "fuzzyclock.userconfig.v1"

    @Published var user: UserConfig { didSet { persist() } }
    /// The working copy for the currently active language (what the UI edits).
    @Published var active: LanguageConfig { didSet { publishActive() } }
    @Published var availableLanguages: [String] = []

    /// True while CODE assigns `active` (language switch, reset, live reload).
    /// Without it the didSet write-back would re-write the very file we just
    /// loaded — and turn every pristine resource into a user file.
    private var applyingProgrammatically = false
    /// Content written by our own last save, per language, so the reload poll
    /// can tell our own writes apart from external edits.
    private var lastSavedData: [String: Data] = [:]

    private init() {
        let data = (try? JSONDecoder().decode(UserConfig.self,
            from: UserDefaults.standard.data(forKey: Self.defaultsKey) ?? Data())) ?? UserConfig()
        Self.migrateLegacyOverrides()
        let langs = Self.scanLanguages()
        let lang = data.languageOverride.flatMap { langs.contains($0) ? $0 : nil }
            ?? Locale.current.language.languageCode?.identifier ?? "en"
        let chosen = langs.contains(lang) ? lang : (langs.first ?? "en")
        user = data
        active = Self.loadResource(chosen) ?? LanguageConfig(language: chosen, hourWords: [], slots: [])
        availableLanguages = langs
    }

    // MARK: - File locations

    nonisolated static var userDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FuzzyClock", isDirectory: true)
    }

    nonisolated static func userFileURL(_ language: String, dir: URL? = nil) -> URL {
        (dir ?? userDir).appendingPathComponent("fuzzy.\(language).json")
    }

    // MARK: - Resource loading

    /// User JSON wins over the bundled one; nil only if neither exists.
    nonisolated static func loadResource(_ language: String) -> LanguageConfig? {
        loadUserFile(language) ?? loadBundleResource(language)
    }

    nonisolated static func loadUserFile(_ language: String, dir: URL? = nil) -> LanguageConfig? {
        guard let data = try? Data(contentsOf: userFileURL(language, dir: dir)),
              let config = try? JSONDecoder().decode(LanguageConfig.self, from: data)
        else { return nil }
        return config
    }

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

    nonisolated private static func loadBundleResource(_ language: String) -> LanguageConfig? {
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

    /// Languages available in the bundle plus any user files.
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
        let files = (try? FileManager.default.contentsOfDirectory(atPath: userDir.path)) ?? []
        for name in files where name.hasPrefix("fuzzy.") && name.hasSuffix(".json") {
            let lang = name.dropFirst("fuzzy.".count).dropLast(".json".count)
            if !lang.isEmpty { found.insert(String(lang)) }
        }
        return found.sorted()
    }

    // MARK: - Active language

    var activeLanguage: String { active.language }

    var presetNames: [String] {
        (active.presets?.keys.sorted()) ?? []
    }

    func setLanguage(_ language: String) {
        user.languageOverride = language
        applyLanguage(language)
    }

    /// Switch the active config WITHOUT touching the user's language pin.
    /// Used for the "auto" resolution, which must not persist as a pin.
    func applyLanguage(_ language: String) {
        applyingProgrammatically = true
        active = Self.loadResource(language) ?? active
        applyingProgrammatically = false
    }

    func applyPreset(_ name: String) {
        guard let slots = active.presets?[name] else { return }
        active.slots = slots   // user edit → written back to the JSON file
    }

    /// Delete the user JSON for the active language; the bundled one shows again.
    func resetLanguage() {
        try? FileManager.default.removeItem(at: Self.userFileURL(active.language))
        lastSavedData[active.language] = nil
        applyingProgrammatically = true
        active = Self.loadBundleResource(active.language) ?? active
        applyingProgrammatically = false
    }

    // MARK: - Live reload (5-second tick)

    /// Reload the active language's JSON if it changed on disk and it wasn't us
    /// who changed it. Deleted file → fall back to the bundled resource.
    func reloadIfChanged() {
        let url = Self.userFileURL(active.language)
        if let data = try? Data(contentsOf: url) {
            guard data != lastSavedData[active.language] else { return }
            guard let config = try? JSONDecoder().decode(LanguageConfig.self, from: data),
                  config != active
            else { return }
            lastSavedData[active.language] = data
            applyingProgrammatically = true
            active = config
            applyingProgrammatically = false
        } else if lastSavedData[active.language] != nil {
            lastSavedData[active.language] = nil
            applyingProgrammatically = true
            active = Self.loadBundleResource(active.language) ?? active
            applyingProgrammatically = false
        }
    }

    // MARK: - Persistence

    /// User edit (UI field, preset button): write the whole config back to the
    /// language's JSON file — pretty, so it stays a pleasant editing target.
    private func publishActive() {
        guard !applyingProgrammatically else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(active) else { return }
        do {
            try FileManager.default.createDirectory(at: Self.userDir, withIntermediateDirectories: true)
            try data.write(to: Self.userFileURL(active.language), options: .atomic)
            lastSavedData[active.language] = data
        } catch {
            NSLog("FuzzyClock: could not write \(Self.userFileURL(active.language).path): \(error)")
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }

    /// One-off: the pre-JSON mechanism kept per-language edits as a
    /// UserConfig.overrides blob in UserDefaults. Lift them into JSON files
    /// (only where no file exists yet), then they're ignored for good.
    private struct LegacyOverrides: Decodable {
        var overrides: [String: LanguageConfig]?
    }

    private static func migrateLegacyOverrides() {
        guard let raw = UserDefaults.standard.data(forKey: defaultsKey),
              let legacy = try? JSONDecoder().decode(LegacyOverrides.self, from: raw),
              let overrides = legacy.overrides, !overrides.isEmpty
        else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        for (language, config) in overrides
        where !FileManager.default.fileExists(atPath: userFileURL(language).path) {
            guard let data = try? encoder.encode(config) else { continue }
            do {
                try FileManager.default.createDirectory(at: userDir, withIntermediateDirectories: true)
                try data.write(to: userFileURL(language), options: .atomic)
            } catch {
                NSLog("FuzzyClock: migration of \(language) override failed: \(error)")
            }
        }
        // Consume the blob: strip the legacy "overrides" key so this migration
        // does not resurrect deleted user files on every launch.
        if var obj = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
           obj["overrides"] != nil {
            obj["overrides"] = nil
            if let stripped = try? JSONSerialization.data(withJSONObject: obj) {
                UserDefaults.standard.set(stripped, forKey: defaultsKey)
            }
        }
    }
}
