# Homebrew-Auslieferung

Kanonische Quelle des Casks ist dieses Verzeichnis; der Tap
(`homebrew-fuzzy-clock`, aktuell unter `tmatzke1905/`, Umzug nach `lollipop-apps/`
in Vorbereitung) wird damit gespiegelt.

## Datei

- `Casks/fuzzy-clock.rb` — der Cask. Pinned auf das jeweils notarisierte
  Release-Artefakt `FuzzyClock-<version>-macOS-arm64-notarized.zip` aus den
  GitHub-Releases dieses Repos (arm64-only, macOS 14+).
- `tap-README.md` — wird im Tap-Repo zu `README.md` (Install + Bump-Flow).

## Nach jedem Release aktualisieren

1. Release taggen und das notarisierte Zip anhängen (`make-app.sh` → notarytool →
   `gh release create/edit`).
2. Cask bumpen — hier `version` und `sha256` setzen (`shasum -a 256 <zip>`), oder
   bequem via `brew livecheck`/`brew bump` gegen den Tap.
3. Diese Datei in den Tap-Klon kopieren und **vor dem Push** verifizieren:

```sh
TAP="$(brew --repository)/Library/Taps/<owner>/homebrew-fuzzy-clock"
cp Homebrew/Casks/fuzzy-clock.rb "$TAP/Casks/"
brew style <owner>/fuzzy-clock/fuzzy-clock
brew audit --cask --strict --online <owner>/fuzzy-clock/fuzzy-clock
```

`audit --online` lädst das echte Release-Artefakt und prüft die sha256 — erst dann
den Tap pushen.

## Pitfalls (aktenkundig, brew 7)

- `livecheck`-Shorthand `:latest` existiert nicht — explizite
  `…/releases/latest`-URL + `strategy :github_latest` verwenden.
- `depends_on macos: ">= :sonoma"` ist deprecated — neue Symbol-Syntax
  `depends_on macos: :sonoma` (brew style --fix korrigiert das).
- Tap-Repo-Namen zwingend `homebrew-<name>`; Cask-Dateiname = Token
  (`fuzzy-clock.rb`).
- Casks müssen im Unterordner `Casks/` liegen, sonst findet brew sie nicht.
