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
            "settings_title": "Einstellungen",
            "menu_settings": "Einstellungen…",
            "menu_quit": "Fuzzy Clock beenden",
            "language": "Sprache",
            "language_auto": "Automatisch",
            "color_left": "Farbe links (−2,5 min)",
            "color_right": "Farbe rechts (+2,5 min)",
            "autostart": "Beim Anmelden starten",
            "autostart_hint": "Autostart ist nur im fertigen App-Bundle verfügbar (nicht bei `swift run`).",
            "hours_section": "Wort für die Stunde — erscheint im Text anstelle von %s",
            "hour_label": "%d Uhr:",
            "presets": "Presets:",
            "reset": "Zurücksetzen",
            "template_placeholder": "Text mit %s",
            "hour_current": "aktuelle",
            "hour_next": "nächste",
        ],
        "en": [
            "tab_general": "General",
            "tab_hours": "Hours",
            "tab_minutes": "Minutes",
            "settings_title": "Settings",
            "menu_settings": "Settings…",
            "menu_quit": "Quit Fuzzy Clock",
            "language": "Language",
            "language_auto": "Automatic",
            "color_left": "Left colour (−2.5 min)",
            "color_right": "Right colour (+2.5 min)",
            "autostart": "Launch at login",
            "autostart_hint": "Autostart is only available in the built app bundle (not with `swift run`).",
            "hours_section": "Word for the hour — appears in the text instead of %s",
            "hour_label": "%d o'clock:",
            "presets": "Presets:",
            "reset": "Reset",
            "template_placeholder": "Text with %s",
            "hour_current": "current",
            "hour_next": "next",
        ],
    ]

    static func t(_ key: String, _ language: String) -> String {
        let lang = String(language.prefix(2)).lowercased()
        return strings[lang]?[key] ?? strings["de"]?[key] ?? key
    }
}
