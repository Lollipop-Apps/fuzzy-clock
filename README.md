# Fuzzy Clock

Uhrzeit in der macOS-Menüleiste — aber ehrlich vage: „Kurz vor halb Neun" statt 08:33. Alle 5 Minuten ±2,5 min, 12h-Format, Textfarbe wandert über das Zeitfenster zwischen zwei frei wählbaren Farben.

- Deutsch mit Ost-/West-Presets (Ost ist Auslieferungszustand; Radio „aktuelle/nächste Stunde" pro Minuten-Slot), Englisch als Beispiel für weitere Sprachen.
- Alle Texte (Stundenwörter + 12 Minuten-Templates) in den Einstellungen editierbar.
- Sprache, Farben, Autostart: Einstellungen-Tab „Allgemein".

## Installation

Am einfachsten über Homebrew (Apple Silicon, macOS 14+, notarisiert):

```bash
brew tap lollipop-apps/fuzzy-clock
brew install --cask fuzzy-clock
```

Alternativ das notarisierte Zip aus den [Releases](https://github.com/Lollipop-Apps/fuzzy-clock/releases) laden und `FuzzyClock.app` nach `/Applications` ziehen. Der Cask liegt unter `Homebrew/` im Repo (Details und Update-Flow: [Homebrew/README.md](Homebrew/README.md)).

## Bauen & Starten

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun swift run
```

Oder `Package.swift` in Xcode öffnen → Schema FuzzyClock → ⌘R.

Details für Mitbauer:innen und Coding-Agents: [AGENTS.md](AGENTS.md). Produktidee: [IDEA.md](IDEA.md).
