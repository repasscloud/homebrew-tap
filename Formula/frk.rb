class Frk < Formula
  desc "Build, deploy and release Flutter apps the same way, from your own machine"
  homepage "https://repasscloud.com/products/frk/"
  license "MIT"

  depends_on macos: :sonoma

  on_macos do
    if Hardware::CPU.arm?
      url "https://github.com/repasscloud/flutter-release-kit/releases/download/v0.3.0/frk-0.3.0-aarch64-apple-darwin.tar.gz"
      sha256 "REPLACE_WITH_ARM64_SHA256"
    else
      url "https://github.com/repasscloud/flutter-release-kit/releases/download/v0.3.0/frk-0.3.0-x86_64-apple-darwin.tar.gz"
      sha256 "REPLACE_WITH_X86_64_SHA256"
    end
  end

  def install
    bin.install "frk"
  end

  def caveats
    <<~EOS
      frk requires Flutter. Install it with:
        brew install --cask flutter
      or follow https://docs.flutter.dev/get-started/install
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/frk --version")
  end
end
