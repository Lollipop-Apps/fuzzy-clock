cask "fuzzy-clock" do
  version "0.3.2"
  sha256 "58a8480065057827389cbc3916f6dcf32450dead7dbf52af223edde539ce8b19"

  url "https://github.com/tmatzke1905/fuzzy-clock/releases/download/v#{version}/FuzzyClock-#{version}-macOS-arm64-notarized.zip"
  name "Fuzzy Clock"
  desc "Menu bar clock that shows the time honestly vague"
  homepage "https://github.com/tmatzke1905/fuzzy-clock"

  livecheck do
    url "https://github.com/tmatzke1905/fuzzy-clock/releases/latest"
    strategy :github_latest
  end

  # Built arm64-only (make-app.sh); Intel Macs would install an unusable binary.
  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "FuzzyClock.app"

  zap trash: [
    "~/Library/Application Support/FuzzyClock",
    "~/Library/Preferences/de.lollipop-apps.fuzzyclock.plist",
  ]
end
