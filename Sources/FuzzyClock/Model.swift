import Foundation

/// Which clock hour a minute phrase refers to: the current one or the next.
/// This is THE structural switch that makes Ost vs. West work — there is no
/// "region" concept in the schema (see AGENTS.md).
enum HourRef: String, Codable, CaseIterable, Identifiable {
    case current
    case next
    var id: String { rawValue }
    var label: String {
        switch self {
        case .current: return "aktuelle Stunde"
        case .next:    return "nächste Stunde"
        }
    }
}

/// One 5-minute slot. `template` contains the placeholder `%s`, which is
/// replaced by the (user-editable) word of the hour picked by `hourRef`.
struct MinuteSlot: Codable, Identifiable, Equatable {
    var minutes: Int          // 0, 5, 10, ..., 55
    var template: String      // e.g. "Viertel %s" or "10 vor halb %s"
    var hourRef: HourRef

    var id: Int { minutes }
}

/// Everything that comes out of one language's resource file.
struct LanguageConfig: Codable, Equatable {
    var language: String
    var hourWords: [String]              // index 0 = 1 Uhr ... index 11 = 12 Uhr
    var slots: [MinuteSlot]              // the active/default texts
    var presets: [String: [MinuteSlot]]? // e.g. "Ost", "West" — full slot arrays
}

/// Persisted user state: colors, language pin. Language VALUES never live
/// here — they are JSON files (see ConfigStore); the former `overrides` blob
/// is migrated on first launch and ignored since.
struct UserConfig: Codable, Equatable {
    struct HexColor: Codable, Equatable {
        var red: Double
        var green: Double
        var blue: Double
    }

    var languageOverride: String? = nil
    var colorStart: HexColor = HexColor(red: 0.45, green: 0.45, blue: 0.50) // -2.5 min
    var colorEnd: HexColor = HexColor(red: 0.10, green: 0.10, blue: 0.12)   // +2.5 min
}
