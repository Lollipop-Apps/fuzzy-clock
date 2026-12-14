cask "fuzzy-clock" do
  version "0.4.3"
  sha256 "a59271e037e966aec1ae673041bd13373cd93a791542396153385bbabd8dd876"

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
