cask "my-little-crm" do
  version "1.2.0"
  sha256 "3ef2f11c1083c6f3679b55e943945b5737fa74d991cad859a86a429be65351c6"

  url "https://github.com/repasscloud/my-little-crm/releases/download/v#{version}/my-little-crm-#{version}-macos.zip"
  name "My Little CRM"
  desc "Private, offline record of who you spoke with and what was said"
  homepage "https://github.com/repasscloud/my-little-crm"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates false
  depends_on arch: :arm64
  depends_on macos: :monterey

  app "My Little CRM.app"

  # The records themselves are in the container: only --zap moves them to the Trash.
  zap trash: [
    "~/Library/Application Scripts/com.repasscloud.mylittlecrm",
    "~/Library/Containers/com.repasscloud.mylittlecrm",
    "~/Library/Preferences/com.repasscloud.mylittlecrm.plist",
  ]
end
