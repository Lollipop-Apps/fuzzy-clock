# AGENTS.md — Fuzzy Clock

Kontext für Coding-Agents (Leo via Xcode-ACP, Claude, Codex …). Produktanforderungen: siehe [IDEA.md](IDEA.md) — das ist die Quelle der Wahrheit für WAS, diese Datei für WIE.

## Was ist das

macOS-Menüleisten-App: zeigt die Uhrzeit nur grob („Kurz vor halb Neun"), alle 5 Minuten ±2,5 min, 12h-Format. Textfarbe wandert kontinuierlich zwischen zwei konfigurierbaren Farben über das 5-Minuten-Fenster.

## Build & Test

Der CLI-Default (`xcode-select`) zeigt auf den MacStudio-Rechner auf die CommandLineTools — **die fehlen die SwiftUIMacros-Plugins**, `swift build` crasht dann mit „SwiftUIMacros not found". Immer gegen die volle Xcode-Toolchain bauen:

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun swift build
xcrun swift test
xcrun swift run          # erscheint in der Menüleiste, kein Dock-Icon
```

In Xcode: `Package.swift` öffnen (kein .xcodeproj nötig), Schema FuzzyClock, ⌘R.

## Architektur

| Datei | Job |
|---|---|
| `Engine.swift` | Pure Logik: Slot-Rundung (±2,5 min, Mitternachts-Wrap), 12h, Farb-Progress 0…1, Text-Rendering. Keine AppKit-Abhängigkeit — hier wird getestet. |
| `Model.swift` | `MinuteSlot` (minutes, template, hourRef), `LanguageConfig`, `UserConfig`. Alles Codable. |
| `ConfigStore.swift` | Lädt `Resources/fuzzy.<lang>.json`, legt User-Edits (UserDefaults, Key `fuzzyclock.userconfig.v1`) darüber. |
| `StatusController.swift` | NSStatusItem, 5s-Timer, Farb-Interpolation, Menu. |
| `SettingsView.swift` | Settings-Fenster mit 3 Tabs: Allgemein (Farben, Autostart, Sprache), Stunden (12 Wort-Felder), Minuten (12 Slots mit Radio-Buttons + Presets). |
| `Tests/…` | Lädt die ECHTEN `fuzzy.de.json`/`fuzzy.en.json` per Dateipfad — die IDEA.md-Tabelle ist direkt verifiziert. |

## Entschieden — nicht erneut aufmachen

1. **Kein „Region"-Konzept.** Ost/West ist kein Modell-Feld. Jeder Slots hat Text-Template mit `%s`-Platzhalter + Radio `hourRef` (aktuelle/nächste Stunde). Ost und West sind nur **Presets** in `fuzzy.de.json` (`presets`-Objekt), die Templates + Radios setsweise setzen. (Thomas, 27.11.)
2. **Stundentexte sind editierbar** — 12 Felder im Stunden-Tab, `%s` wird damit ersetzt. (Thomas, 27.11.)
3. **NSStatusItem statt MenuBarExtra**: MenuBarExtra rendert sein Label als Template-Image → eigene Farben gehen verloren. Der Farbverlauf ist Kernfeature, daher AppKit-StatusItem mit `attributedTitle`.
4. **Eine Sprache = eine JSON-Datei** im Bundle (`fuzzy.<lang>.json` mit `hourWords`, `slots`, `presets`). Neue Sprache = neue Datei, kein Code.
5. **Swift 6 Strict Concurrency** aktiv (tools-version 6.2): Timer per target/selector statt @Sendable-Closure; Isolation über `@MainActor`-Klassen; Engine bewusst nicht-isoliert (pure structs).

## Grenzen / bekannte Baustellen

- **Autostart (`SMAppService`) braucht ein echtes .app-Bundle.** Bei `swift run` zeigt der Settings-Tab einen Hinweis statt abzustürzen. Für Produktion: Target als App bundlen (Xcode-App-Template oder `xcodebuild` + plist mit `LSUIElement`).
- Settings-Fenster ist ein echtes `NSWindow` mit `NSHostingView` (Statusmenu → "Einstellungen…"). Kein `showSettingsWindow:`-Selector-Hack mehr — der war auf neueren macOS-Versionen tot und das Fenster blieb unsichtbar.
- Ressourcen-Lookup sucht bewusst zwei Bundle-Kandidaten (Bundle.module + `FuzzyClock_FuzzyClock.bundle` neben dem Executable) und zwei Ebenen (Bundle-Root + `Resources/`-Unterordner), weil `.copy("Resources")` die Dateien nach `Contents/Resources/Resources/` nestet. `FuzzyClock --selftest` verifiziert das in Sekunden.
- `UserConfig.overrides` speichert pro Sprache die volle Config; Löschen eines Overrides = „Zurücksetzen"-Button.
