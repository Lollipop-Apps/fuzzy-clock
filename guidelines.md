# guidelines.md — Fuzzy Clock

Verbindliche Arbeitsregeln für Coding-Agents in diesem Repo (Leo via Xcode-ACP, Claude, Codex …). Einstieg mit Build-Befehlen: [AGENTS.md](AGENTS.md). Produktanforderungen (WAS): [IDEA.md](IDEA.md). Diese Datei ist das WIE: Stil, Architektur, getroffene Entscheidungen, bekannte Fallen.

## Style (Pflicht, 30.11.)

Code folgt dem [Google Swift Style Guide](https://google.github.io/swift/)
(2-Space-Indentation, 100 Zeichen, Trailing Commas, `///`-Docs).
Offizielles Werkzeug ist `swift-format` aus der Xcode-Toolchain; Config liegt als
`.swift-format` im Repo-Root. Vor jedem Commit:

```bash
xcrun swift-format --recursive --in-place --configuration .swift-format Sources Tests
```

**Doku-first-Doktrin:** vor jeder Implementierung die relevante Apple-Doku-Seite
(developer.apple.com/documentation/…) lesen — Doku ist Wahrheit, Verhalten wird nicht
erraten (bes. SwiftUI, plattformspezifisch). Force-Unwraps nur mit
Invarianten-Kommentar. Details + verifizierte SwiftUI-Fallen: Skill `swift-style`.

## Release-Bundle & Signieren

Release-/Produktions-Bundle: `./make-app.sh` (optional `--run`) → `dist/FuzzyClock.app`
(LSUIElement, `Info.plist` mit Bundle-ID `de.lollipop-apps.fuzzyclock` — Domain
lollipop-apps.de, am 30.11. bei INWX registriert; stabil halten, SMAppService keyt den
Autostart darauf; inside-out codesign, `--selftest`-Smoke-Test aus dem Bundle).
Signier-Identität wird automatisch gewählt: Developer ID Application (hardened runtime +
timestamp, notarization-ready) > Apple Development > ad-hoc. Pitfall bei „0 valid
identities" trotz vorhandenem Zert: fehlt das WWDR-G3-Zwischenzertifikat in der Kette
(`security verify-cert` zeigt `CSSMERR_TP_NOT_TRUSTED`) — lösen mit Download von
apple.com/certificateauthority/ (AppleWWDRCAG3.cer) und
`security add-certificates -k ~/Library/Keychains/login.keychain-db`.

## Icon-Pipeline

`Icon/AppIcon.icon` (Icon-Composer-Doku: Face- + Background-Layer, je hell/dark über
`image-name-specializations`) kompiliert `actool` zu `Assets.car` — macOS 26+ wählt
daraus die Appearance-Variante; `Icon/icns/*.png` gehen per `iconutil` als
`AppIcon.icns`-Fallback für < 26 mit ins Bundle. Der Build bricht ab, wenn keine
Dark-Rendition im car steckt. Zwei aktenkundige actool-Fallen: ein festes `image-name`
am Layer lässt die Specializations komplett fallen (nur Spezialisierungs-Liste ohne
Basis-Key verwenden), und Layer werden front→back gerendert (Hinten zuerst falsch
herum = unsichtbare Face). Generator der Face-PNGs: `Icon/make_icon_layers.swift`;
Beweis-Hook: `FuzzyClock --icon-probe=<pfad.png>` rendert beide Varianten aus dem car.

## Architektur

| Datei | Job |
|---|---|
| `Engine.swift` | Pure Logik: Slot-Rundung (±2,5 min, Mitternachts-Wrap), 12h, Farb-Progress 0…1, Text-Rendering. Keine AppKit-Abhängigkeit — hier wird getestet. |
| `Model.swift` | `MinuteSlot` (minutes, template, hourRef), `LanguageConfig`, `UserConfig`. Alles Codable. `UserConfig` trägt die User-Settings: Farben, Sprachpin und `autoAdaptBackground` („Automatische Anpassung an Hintergrundfarbe", Default AN). `UserConfig` hat einen handgeschriebenen `init(from:)`: neue Felder decodieren fehlend auf ihren Default (`decodeIfPresent`), Bestandsfelder bleiben strikt — der synthetisierte Decoder wirft sonst `keyNotFound` und ConfigStore fiele auf ein nacktes `UserConfig()` zurück (Farben/Sprachpin weg). Verifiziert in `UserConfigTests`. |
| `ConfigStore.swift` | Werte-Quelle ist `~/Library/Application Support/FuzzyClock/fuzzy.<lang>.json` (User-JSON schlägt Bundle-JSON; UI-Edits werden dorthin zurückgeschrieben, 5s-Live-Reload). User-Settings (Farben, Sprache) in UserDefaults. Alte Overrides-Blobs werden einmalig migriert. Decode-Fehler eines VORHANDENEN Blobs loggt genau ein NSLog, bevor der Fallback auf Auslieferungs-Defaults greift (Härtung 14.12., Review-Befund PR #33: sonst verliert der Nutzer still Farben + Sprachpin); Erststart loggt nicht. |
| `StatusController.swift` | NSStatusItem, 5s-Timer, Farb-Interpolation, Menu. Adaptive Kontrast-Pille (11.12.): `FuzzyEngine.pillFill` bestimmt Füllseite (dunkel/hell) und Intensität aus Text- und Wallpaper-Luminanz auf WCAG-AA ≥ 4.5:1; Wallpaper-Luminanz via konfigurierbaren Poll (Default 60 s, `defaults write de.lollipop-apps.fuzzyclock wallpaperPollSeconds -int N`) über `Wallpaper.swift`; zusätzlich sofortiges Re-Sampling bei Space-Wechsel (`NSWorkspace.activeSpaceDidChangeNotification` — das EINZIGE offizielle Event in der Runde) und Display-Umbau (`NSApplication.didChangeScreenParametersNotification`). Die gesamte Hintergrund-Erkennung hängt hinter dem Toggle „Automatische Anpassung an Hintergrundfarbe" (Appearance-Karte, Default AN): AUS heißt kein einziger `Wallpaper`-Aufruf (Poll, Space-Trigger und ScreenCaptureKit aus), Pille läuft mit `wallpaperLum = nil`; wirkt sofort ohne Neustart über ein Abo auf `ConfigStore.$user`. `menuNeedsUpdate` baut das Kalender-Popup bei jedem Menü-Öffnen neu auf — sonst zeigt die erste Frame die letzte Sekunde vor dem Öffnen (SwiftUI rendert das View-item nur auf TimelineView-Ticks). |
| `Wallpaper.swift` | Desktop-Luminanz für die Pille. Quelle 1 (ohne Berechtigung): `desktopImageURL` als 16-px-Daumenkino — scheitert planmäßig bei Ordner-Shuffles (URL = Ordner, verifiziert) und dynamischem .heic. Quelle 2 (Grundwahrheit): ScreenCaptureKit-Streifen des gerenderten Menüleisten-Balkens, eigene Fenster per pid ausgeschlossen (keine Rückkopplung); kostet einmalig Bildschirmaufnahme-TCC. Test-Hook `--wallpaper-probe=<pfad.png>`. macOS hat KEIN offizielles Wallpaper-Change-Event (Doku 11.12.). |
| `SettingsView.swift` | Settings-Fenster im System-Einstellungen-Stil (Redesign 07.12., Vorsaint-Screenshot): `NavigationSplitView` mit Sidebar-Navigation (System: Allgemein; Texte: Stunden, Minuten; plus eigener Support-Abschnitt #24 mit BMC-Link, Support-Mail und QR), rechts mittig eine responsive Detail-Spalte (max 660pt). Allgemein (Sprache, 2 Farb-Pills, „Automatische Anpassung an Hintergrundfarbe", Autostart, System-Uhr), Stunden (12 Wort-Felder), Minuten (12 Slots mit 0/+1h-Toggle + Presets). Karten als eigene Primitives (Card/SettingRow) statt grouped Form — macOS-27-Forms ignorieren Feldbreiten. Farb-Pills öffnen den geteilten `NSColorPanel` per `ColorPanelController` direkt an der geklickten Pill (SwiftUI-`ColorPicker` hat keine Anker-Kontrolle). |
| `Support.swift` + `AppResources.swift` | Support-Abschnitt (#24): BMC-Link, Support-Mail, QR — ausschliesslich in den Settings. Der Kalender-Popup traegt keinen Support-Fuss mehr (Thomas, 08.12.: reicht in den Settings). AppResources = geteilter Bundle-Ressourcen-Lookup (ConfigStore und QR greifen darauf zu). |
| `Tests/…` | Lädt die ECHTEN `fuzzy.de.json`/`fuzzy.en.json` per Dateipfad — die IDEA.md-Tabelle ist direkt verifiziert. |

## Entschieden — nicht erneut aufmachen

1. **Kein „Region"-Konzept.** Ost/West ist kein Modell-Feld. Jeder Slots hat Text-Template mit `%s`-Platzhalter + Radio `hourRef` (aktuelle/nächste Stunde). Ost und West sind nur **Presets** in `fuzzy.de.json` (`presets`-Objekt), die Templates + Radios setsweise setzen. (Thomas, 27.11.)
2. **Stundentexte sind editierbar** — 12 Felder im Stunden-Tab, `%s` wird damit ersetzt. (Thomas, 27.11.)
3. **NSStatusItem statt MenuBarExtra**: MenuBarExtra rendert sein Label als Template-Image → eigene Farben gehen verloren. Der Farbverlauf ist Kernfeature, daher AppKit-StatusItem mit `attributedTitle`.
4. **Eine Sprache = eine JSON-Datei** im Bundle (`fuzzy.<lang>.json` mit `hourWords`, `slots`, `presets`). Neue Sprache = neue Datei, kein Code.
5. **Swift 6 Strict Concurrency** aktiv (tools-version 6.2): Timer per target/selector statt @Sendable-Closure; Isolation über `@MainActor`-Klassen; Engine bewusst nicht-isoliert (pure structs).
6. **Werte leben immer in JSON** (Thomas, 30.11.): externes User-JSON unter Application Support ist Quelle der Wahrheit, Bundle-JSON nur Auslieferung; kein UserDefaults-Override-Konzept mehr. Wort-Edits on-disk wirken ohne Rebuild (5s-Timer); `applyingProgrammatically` verhindert, dass programmatisches Setzen zurückgeschrieben wird.
7. **Kein SwiftUI `Settings`-Scene** (30.11.): klassisches `NSApplication.main` — die Scene registrierte auf macOS 27 ein zweites (Phantom-)Settings-Fenster, das mit dem echten NSWindow konkurrierte. Test-Hooks: `--settings [--settings-tab=general|hours|minutes|support]`,
`--render-settings=<pfad.png>` (Offscreen-Render, funktioniert auch bei gesperrtem
Display), `--render-popup=<pfad.png>` (Kalender-Popup headless, #24),
`--icon-probe=<pfad.png>` (beide Icon-Appearance-Varianten aus dem car)
und `--wallpaper-probe=<pfad.png>` (ein ScreenCaptureKit-Streifen der Menüleiste
+ gemessene Luminanz; prüft die Bildschirmaufnahme-TCC — Debug-Binaries müssen
dafür einmalig unter Datenschutz → Bildschirmaufnahme aktiviert werden).
8. **Ost ist Auslieferungsstandard** (Thomas, 06.12.): Default-`slots` in `fuzzy.de.json` = Ost-Variante (Slot 5 „Kurz nach %s", 15 „Viertel %s", 45 „Dreiviertel %s", jeweils `next`). West nur noch Preset. Der Test `testOstIsShippedDefault` erzwingt Default == Ost-Preset. West-Preset Slot 10 = „Kurz nach %s" (IDEA.md-West-Spalte: „Kurz nach Acht" gehört auf :10, nicht auf :05).
9. **Settings im Sidebar-Stil, Toggle statt Radio, ankerbare Farb-Pills** (Thomas, 07.12., nach Vorsaint-Screenshot): `NavigationSplitView`-Sidebar ersetzt die 3 Tabs, Detail mittig/responsiv. Die `hourRef`-Umschaltung ist ein 0/+1h-`Toggle` (ausdrücklich KEIN Schieberegler — „Wording matters"). Der Fenstertitel ist statisch „⚙️ Fuzzy Clock" (über der schmalen Sidebar ist nur ~125pt Platz; der alte lokalisierte „Fuzzy Clock Einstellungen" wurde dort mit „…" abgeschnitten). Farb-Pills öffnen `NSColorPanel` manuell geankert (nicht SwiftUI-`ColorPicker`); das Panel schließt automatisch bei Fokusverlust (Farben wirken live, es gibt nichts zu bestätigen — „Closing must be trivial"), roter Knopf/⌘W gehen weiterhin. Test-Hook `--settings-tab=` bleibt, wählt jetzt die Sidebar-Sektion.

## Grenzen / bekannte Baustellen

- **Autostart (`SMAppService`)**: funktioniert aus dem echten Bundle via `./make-app.sh` (Bundle-ID stabil halten — SMAppService keyt den Login-Item darauf). Bei `swift run` zeigt der Settings-Tab weiter nur den Hinweis.
- Settings-Fenster ist ein echtes `NSWindow` mit `NSHostingView` (Statusmenu → "Einstellungen…"). Kein `showSettingsWindow:`-Selector-Hack mehr — der war auf neueren macOS-Versionen tot und das Fenster blieb unsichtbar.
- Ressourcen-Lookup sucht bewusst drei Bundle-Kandidaten (Bundle.module + `FuzzyClock_FuzzyClock.bundle` neben dem Executable + in `Contents/Resources` des echten .app) und zwei Ebenen (Bundle-Root + `Resources/`-Unterordner), weil `.copy("Resources")` die Dateien nach `Contents/Resources/Resources/` nestet. `FuzzyClock --selftest` verifiziert das in Sekunden.
- `UserConfig` (UserDefaults) enthält nur noch Farben + Sprachpin; der alte `overrides`-Blob wird beim ersten Start in User-JSONs migriert und danach ignoriert.
