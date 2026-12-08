# Homebrew Tap: lollipop-apps/fuzzy-clock

Cask for [Fuzzy Clock](https://github.com/Lollipop-Apps/fuzzy-clock) — the macOS menu bar
clock that shows the time honestly vague („Kurz vor halb Neun" instead of 08:33).

## Install

```sh
brew tap lollipop-apps/fuzzy-clock
brew install --cask fuzzy-clock
```

Requires Apple Silicon and macOS 14 (Sonoma) or later. The app is Developer ID signed
and notarized, so Gatekeeper accepts it without any right-click dance.

## Update flow (for the maintainer)

The cask tracks the app repo's GitHub releases:

1. Tag and publish a release with the asset
   `FuzzyClock-<version>-macOS-arm64-notarized.zip` (see `make-app.sh` in the app repo,
   then notarize + attach).
2. Bump the cask:
   ```sh
   cd "$(brew --repository)/Library/Taps/lollipop-apps/homebrew-fuzzy-clock"
   brew livecheck fuzzy-clock        # shows the newest upstream version
   brew bump --force --tap=lollipop-apps/homebrew-fuzzy-clock fuzzy-clock
   ```
   (or edit `Casks/fuzzy-clock.rb` by hand: `version` + `sha256` from
   `shasum -a 256` of the release zip)
3. Verify before pushing:
   ```sh
   brew style fuzzy-clock
   brew audit --cask --strict --online fuzzy-clock
   ```

The canonical source of the cask file lives in the app repo under `Homebrew/`; this
tap is kept in sync with that copy (this README is `Homebrew/tap-README.md` there).
