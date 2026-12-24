#!/bin/bash
# Validate every formula and cask without installing it, so it runs on Linux.
# For each release artifact (macOS and, where there is one, Linux) it checks the download,
# the SHA-256, the archive contents and the binary's architecture, plus the app
# version for casks. It cannot run the macOS binaries, so it does not check what
# --version reports; formula-test.sh and casks-test.sh do that on macOS.
#
# Usage: scripts/validate.sh
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

sha256_of() {
  if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | awk '{print $1}'
}

# Download url $1, check it against sha256 $2 and extract it into $3.
fetch() {
  local url="$1" sha="$2" dir="$3" archive actual
  [[ "$sha" =~ ^[0-9a-f]{64}$ ]] || fail "not a SHA-256: '$sha' for $url"
  mkdir -p "$dir"
  archive="$dir.archive"
  echo "  $url"
  curl -fsSL --retry 3 --max-time 300 -o "$archive" "$url" || fail "cannot download $url"
  actual="$(sha256_of "$archive")"
  [[ "$actual" == "$sha" ]] || fail "sha256 mismatch for $url: declared $sha, actual $actual"
  case "$url" in
    *.tar.gz) tar -xzf "$archive" -C "$dir" ;;
    *.zip) unzip -q "$archive" -d "$dir" ;;
    *) fail "unsupported archive type: $url" ;;
  esac
}

# Check that $1 is an executable binary for the platform in url $2, or for $3
# (aarch64 or x86_64) when the file name doesn't say. Names may use Rust targets
# (aarch64-apple-darwin) or .NET ones (osx-arm64, linux-x64).
check_binary() {
  local bin="$1" url="$2" format="Mach-O" arch info
  [[ -f "$bin" ]] || fail "expected binary not found in $url"
  [[ -x "$bin" ]] || fail "binary is not executable in $url"
  case "${3:-$url}" in
    *linux-arm64*) format="ELF" arch="aarch64" ;;
    *linux-x64*) format="ELF" arch="x86-64" ;;
    *aarch64* | *osx-arm64*) arch="arm64" ;;
    *x86_64* | *osx-x64*) arch="x86_64" ;;
    *) fail "no architecture in $url" ;;
  esac
  info="$(file -b "$bin")"
  [[ "$info" == *"$format"*"$arch"* ]] || fail "expected a $format $arch binary in $url, got: $info"
}

validate_formula() {
  local file="$1" name pairs url sha version dir bin n=0
  name="$(basename "$file" .rb)"
  echo "==> formula $name"
  # One "url sha256" line per artifact; a url without a sha256 is an error.
  pairs="$(awk -F'"' '
    /^ *url "/    { if (url != "") exit 1; url = $2 }
    /^ *sha256 "/ { if (url == "") exit 1; print url, $2; url = "" }
    END           { if (url != "") exit 1 }
  ' "$file")" || fail "url and sha256 lines do not pair up in $file"
  [[ -n "$pairs" ]] || fail "no artifacts in $file"

  while read -r url sha; do
    n=$((n + 1))
    dir="$WORK/$name-$n"
    fetch "$url" "$sha" "$dir"
    version="$(sed -nE 's|.*/download/v([^/]+)/.*|\1|p' <<<"$url")"
    [[ -n "$version" && "$url" == *"/$name-$version-"* ]] ||
      fail "release tag and file name disagree on the version: $url"
    # Homebrew enters a tarball's single top-level directory before installing.
    bin="$dir/$name"
    [[ -f "$bin" ]] || bin="$dir/$(basename "$url" .tar.gz)/$name"
    check_binary "$bin" "$url"
  done <<<"$pairs"
}

validate_cask() {
  local file="$1" name version template app arch sha url dir exe cpu arches="arm intel"
  name="$(basename "$file" .rb)"
  echo "==> cask $name"
  version="$(sed -nE 's/^ *version "([^"]+)".*/\1/p' "$file")"
  template="$(sed -nE 's/^ *url "([^"]+)".*/\1/p' "$file")"
  app="$(sed -nE 's/^ *app "([^"]+)".*/\1/p' "$file")"
  [[ -n "$version" && -n "$template" && -n "$app" ]] || fail "cannot read version, url or app from $file"

  # An Apple Silicon-only cask has one sha256, and must tell Homebrew so.
  if grep -qE '^ *sha256 "' "$file"; then
    grep -q '^ *depends_on arch: :arm64' "$file" || fail "$file has one sha256 but no depends_on arch: :arm64"
    arches="arm"
  fi
  for arch in $arches; do
    if [[ "$arches" == arm ]]; then
      sha="$(sed -nE 's/^ *sha256 "([0-9a-f]{64})".*/\1/p' "$file")"
    else
      sha="$(sed -nE "s/^.*[[:space:]]$arch:[[:space:]]+\"([0-9a-f]{64})\".*/\1/p" "$file")"
    fi
    url="${template//'#{version}'/$version}"
    if [[ "$arch" == arm ]]; then url="${url//'#{arch}'/aarch64}"; else url="${url//'#{arch}'/x86_64}"; fi
    dir="$WORK/$name-$arch"
    fetch "$url" "$sha" "$dir"
    [[ -f "$dir/$app/Contents/Info.plist" ]] || fail "$app has no Info.plist in $url"
    # Checks the version, and the bundle id against the one the zap paths use.
    exe="$(python3 - "$dir/$app/Contents/Info.plist" "$version" "$file" <<'PY'
import plistlib, sys
plist, version, cask = sys.argv[1:]
with open(plist, "rb") as f:
    info = plistlib.load(f)
if info["CFBundleShortVersionString"] != version:
    sys.exit(f"cask declares {version} but bundle reports {info['CFBundleShortVersionString']}")
with open(cask) as f:
    if f"/{info['CFBundleIdentifier']}.plist" not in f.read():
        sys.exit(f"bundle id {info['CFBundleIdentifier']} does not match the cask's zap paths")
print(info["CFBundleExecutable"])
PY
)" || fail "bundle metadata check failed for $url"
    if [[ "$arch" == arm ]]; then cpu=aarch64; else cpu=x86_64; fi
    check_binary "$dir/$app/Contents/MacOS/$exe" "$url" "$cpu"
  done
}

for f in Formula/*.rb; do validate_formula "$f"; done
for f in Casks/*.rb; do validate_cask "$f"; done
echo "All checks passed."
