cask "fuzzy-clock" do
  version "0.4.0"
  sha256 "675e866ad576151999eb3fc51a06749a364b885193aa37a8becdae0000acf56d"

  url "https://github.com/Lollipop-Apps/fuzzy-clock/releases/download/v#{version}/FuzzyClock-#{version}-macOS-arm64-notarized.zip"
  name "Fuzzy Clock"
  desc "Menu bar clock that shows the time honestly vague"
  homepage "https://github.com/Lollipop-Apps/fuzzy-clock"

  livecheck do
    url "https://github.com/Lollipop-Apps/fuzzy-clock/releases/latest"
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
