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
      "sidebar_words": "Texte",
      "general_subtitle": "Farben, Hintergrund, Sprache und Autostart",
      "appearance_section": "Darstellung",
      "minutes_subtitle": "Text für jeden 5-Minuten-Slot, %s wird durch das Stundenwort ersetzt",
      "hour_reference": "Stunden-Referenz",
      "menu_settings": "Einstellungen…",
      "menu_quit": "Fuzzy Clock beenden",
      "language": "Sprache",
      "language_auto": "Automatisch",
      "color_left": "Farbe links (−2,5 min)",
      "color_right": "Farbe rechts (+2,5 min)",
      "auto_adapt": "Automatische Anpassung an Hintergrundfarbe",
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
      "support_section": "Unterstützung",
      "support_subtitle":
        "Fuzzy Clock ist gratis, werbefrei und quelloffen. Wenn es dir gefällt, lad mich auf eine Tasse Kaffee ein.",
      "support_bmc": "Auf Buy Me a Coffee unterstützen",
      "support_bmc_row": "Buy Me a Coffee",
      "support_email_row": "Support per E-Mail",
      "support_qr": "QR-Code",
      "support_qr_caption": "Code mit dem Handy scannen — führt direkt zur Spendenseite.",
      "support_qr_missing": "QR-Bild nicht im Bundle gefunden.",
    ],
    "en": [
      "tab_general": "General",
      "tab_hours": "Hours",
      "tab_minutes": "Minutes",
      "sidebar_basics": "System",
      "sidebar_words": "Texts",
      "general_subtitle": "Colours, background, language and launch at login",
      "appearance_section": "Appearance",
      "minutes_subtitle": "Text for every 5-minute slot, %s is replaced by the hour word",
      "hour_reference": "Hour reference",
      "menu_settings": "Settings…",
      "menu_quit": "Quit Fuzzy Clock",
      "language": "Language",
      "language_auto": "Automatic",
      "color_left": "Left colour (−2.5 min)",
      "color_right": "Right colour (+2.5 min)",
      "auto_adapt": "Automatically adapt to background colour",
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
      "support_section": "Support",
      "support_subtitle":
        "Fuzzy Clock is free, ad-free and open source. If you like it, buy me a cup of coffee.",
      "support_bmc": "Support on Buy Me a Coffee",
      "support_bmc_row": "Buy Me a Coffee",
      "support_email_row": "Support by e-mail",
      "support_qr": "QR code",
      "support_qr_caption": "Scan the code with your phone — it opens the donation page.",
      "support_qr_missing": "QR image not found in bundle.",
    ],
  ]

  static func t(_ key: String, _ language: String) -> String {
    let lang = String(language.prefix(2)).lowercased()
    return strings[lang]?[key] ?? strings["de"]?[key] ?? key
  }
}
