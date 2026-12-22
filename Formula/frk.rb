class Frk < Formula
  desc "Build, deploy and release Flutter apps the same way, from your own machine"
  homepage "https://repasscloud.com/products/frk/"
  url "https://github.com/repasscloud/flutter-release-kit/releases/download/v0.3.0/frk-0.3.0-aarch64-apple-darwin.tar.gz"
  sha256 "1df9c592e124026ed64df89e5f823bb25d96f4783e770a04cce7f6e7041a73d1"
  license "MIT"

  depends_on arch: :arm64
  depends_on macos: :sonoma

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
