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
    case .next: return "nächste Stunde"
    }
  }
}

/// One 5-minute slot. `template` contains the placeholder `%s`, which is
/// replaced by the (user-editable) word of the hour picked by `hourRef`.
struct MinuteSlot: Codable, Identifiable, Equatable {
  var minutes: Int  // 0, 5, 10, ..., 55
  var template: String  // e.g. "Viertel %s" or "10 vor halb %s"
  var hourRef: HourRef

  var id: Int { minutes }
}

/// Everything that comes out of one language's resource file.
struct LanguageConfig: Codable, Equatable {
  var language: String
  var hourWords: [String]  // index 0 = 1 Uhr ... index 11 = 12 Uhr
  var slots: [MinuteSlot]  // the active/default texts
  var presets: [String: [MinuteSlot]]?  // e.g. "Ost", "West" — full slot arrays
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
  var colorStart: HexColor = HexColor(red: 0.45, green: 0.45, blue: 0.50)  // -2.5 min
  var colorEnd: HexColor = HexColor(red: 0.10, green: 0.10, blue: 0.12)  // +2.5 min
  /// „Automatische Anpassung an Hintergrundfarbe" (task t_c0a98af1): AN =
  /// adaptive Kontrast-Pille mit Wallpaper-Erkennung (Verhalten von 0.4.2,
  /// Default). AUS = StatusController ruft Wallpaper.swift nie auf — kein
  /// Poll, kein ScreenCaptureKit, kein Bildschirmaufnahme-Prompt; die Pille
  /// läuft auf dem nil-Fallback der Engine. Fehlender Schlüssel im
  /// persistierten JSON decodiert auf AN (siehe init(from:)).
  var autoAdaptBackground: Bool = true

  /// Default-Konfiguration (frische Installation): ausgelieferte Farben,
  /// Sprache automatisch, Hintergrund-Anpassung AN.
  init() {}

  /// Handgeschrieben statt synthetisiert: der synthetisierte Decoder
  /// verlangt jeden Schlüssel (auf dieser Toolchain empirisch verifiziert,
  /// 14.12.: `keyNotFound` ohne Default-Fallback). Der persistierte Blob in
  /// UserDefaults stammt aber von älteren App-Versionen und kennt später
  /// ergänzte Felder nicht — fiel das Decode fehl, landete ConfigStore beim
  /// kompletten `UserConfig()` und der Nutzer verlor still seine Farben und
  /// seinen Sprachpin. Regel für neue Felder: `decodeIfPresent` + Default;
  /// Bestandsfelder behalten ihre strikte Semantik.
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init()
    languageOverride = try c.decodeIfPresent(String.self, forKey: .languageOverride)
    colorStart = try c.decode(HexColor.self, forKey: .colorStart)
    colorEnd = try c.decode(HexColor.self, forKey: .colorEnd)
    autoAdaptBackground = try c.decodeIfPresent(Bool.self, forKey: .autoAdaptBackground) ?? true
  }
}
