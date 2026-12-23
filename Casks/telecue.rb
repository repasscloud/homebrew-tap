cask "telecue" do
  arch arm: "aarch64", intel: "x86_64"

  version "0.3.0"
  sha256 arm:   "66c39fcb55b4e0c122536ae5e7898ab29f31a81a98d33d069e92256681d324db",
         intel: "019da89979d1eb494c350794f44326a440395a5e49ab870f08d8731910827fe6"

  url "https://github.com/repasscloud/telecue/releases/download/v#{version}/TeleCue-#{version}-#{arch}-apple-darwin.zip"
  name "TeleCue"
  desc "Native teleprompter with an always-on-top floating prompter window"
  homepage "https://github.com/repasscloud/telecue"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates false
  depends_on macos: :sonoma

  app "TeleCue.app"

  zap trash: [
    "~/Library/Application Support/com.repasscloud.TeleCue",
    "~/Library/Caches/com.repasscloud.TeleCue",
    "~/Library/Preferences/com.repasscloud.TeleCue.plist",
    "~/Library/Saved Application State/com.repasscloud.TeleCue.savedState",
  ]
end
