# AGENTS.md — Fuzzy Clock

Kontext für Coding-Agents (Leo via Xcode-ACP, Claude, Codex …). Produktanforderungen:
siehe [IDEA.md](IDEA.md) — das ist die Quelle der Wahrheit für WAS.
**Vor jeder Änderung: [guidelines.md](guidelines.md) lesen — die ist verbindlich für
das WIE** (Stil-Regeln + Doku-first-Doktrin, Release-/Signier-Pipeline, Icon-Pipeline,
Architektur-Tabelle, Entscheidungen „nicht erneut aufmachen", bekannte Fallen).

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
Release-Bundle: `./make-app.sh` (Einzelheiten: guidelines.md).
