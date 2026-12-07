import Foundation

/// Label translations for settings UI and status menu.
/// The language picker deliberately overrides the system locale, so SwiftUI's
/// LocalizedStringKey (system-locale driven) cannot follow it — labels resolve
/// against the ACTIVE app language instead. Unknown languages fall back to
/// German (primary app language).
enum L10n {
  private static let strings: [String: [String: String]] = [
    "de": [
      "tab_general": "Allgemein",
      "tab_hours": "Stunden",
      "tab_minutes": "Minuten",
      "sidebar_basics": "System",
      "sidebar_words": "Worttexte",
      "general_subtitle": "Farben, Sprache und Autostart",
      "appearance_section": "Darstellung",
      "minutes_subtitle": "Text für jeden 5-Minuten-Slot, %s wird durch das Stundenwort ersetzt",
      "hour_reference": "Stunden-Referenz",
      "menu_settings": "Einstellungen…",
      "menu_quit": "Fuzzy Clock beenden",
      "language": "Sprache",
      "language_auto": "Automatisch",
      "color_left": "Farbe links (−2,5 min)",
      "color_right": "Farbe rechts (+2,5 min)",
      "autostart": "Beim Anmelden starten",
      "autostart_hint":
        "Autostart ist nur im fertigen App-Bundle verfügbar (nicht bei `swift run`).",
      "hours_section": "Wort für die Stunde — erscheint im Text anstelle von %s",
      "hour_label": "%d Uhr:",
      "presets": "Presets:",
      "reset": "Zurücksetzen",
      "template_placeholder": "Text mit %s",
      "hour_current": "aktuelle",
      "hour_next": "nächste",
      "system_clock_section": "System-Uhr",
      "system_clock_dial": "Auf Analog-Minimal reduzieren",
      "system_clock_open_settings": "Uhr-Optionen in den Systemeinstellungen öffnen",
      "system_clock_info":
        "Ersetzen oder ausblenden lässt sich die System-Uhr auf macOS 26+ nicht — der Schalter dazu liegt in einem geschützten Bereich, den keine App schreiben darf (verifiziert auf 27.2). Der kleinste legale Hebel: Analog-Zeiger ohne Datum, gut ⅓ der Breite, aus den Augen. Stets umkehrbar; die Menüleiste flackert kurz.",
    ],
    "en": [
      "tab_general": "General",
      "tab_hours": "Hours",
      "tab_minutes": "Minutes",
      "sidebar_basics": "System",
      "sidebar_words": "Word texts",
      "general_subtitle": "Colours, language and launch at login",
      "appearance_section": "Appearance",
      "minutes_subtitle": "Text for every 5-minute slot, %s is replaced by the hour word",
      "hour_reference": "Hour reference",
      "menu_settings": "Settings…",
      "menu_quit": "Quit Fuzzy Clock",
      "language": "Language",
      "language_auto": "Automatic",
      "color_left": "Left colour (−2.5 min)",
      "color_right": "Right colour (+2.5 min)",
      "autostart": "Launch at login",
      "autostart_hint":
        "Autostart is only available in the built app bundle (not with `swift run`).",
      "hours_section": "Word for the hour — appears in the text instead of %s",
      "hour_label": "%d o'clock:",
      "presets": "Presets:",
      "reset": "Reset",
      "template_placeholder": "Text with %s",
      "hour_current": "Current",
      "hour_next": "Next",
      "system_clock_section": "System clock",
      "system_clock_dial": "Reduce to minimal analog dial",
      "system_clock_open_settings": "Open clock options in system settings",
      "system_clock_info":
        "macOS 26+ lets no app replace or hide the system clock — the switch lives in a protected area apps may not write (verified on 27.2). The smallest legal lever: an analog dial without date, roughly ⅓ the width, out of sight. Always reversible; the menu bar flickers briefly.",
    ],
  ]

  static func t(_ key: String, _ language: String) -> String {
    let lang = String(language.prefix(2)).lowercased()
    return strings[lang]?[key] ?? strings["de"]?[key] ?? key
  }
}
