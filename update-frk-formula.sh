#!/bin/bash
# Update Formula/frk.rb to a new release: sets the version in both URLs and
# writes the SHA-256 of each tarball. Run from inside the tap repo root.
#
# Usage: ./update-frk-formula.sh <version> <arm64.tar.gz> <x86_64.tar.gz>
# Example:
#   ./update-frk-formula.sh 0.3.0 \
#     ~/dist/frk-0.3.0-aarch64-apple-darwin.tar.gz \
#     ~/dist/frk-0.3.0-x86_64-apple-darwin.tar.gz
set -euo pipefail

if [[ $# -ne 3 ]]; then
  echo "usage: $0 <version> <arm64.tar.gz> <x86_64.tar.gz>" >&2
  exit 2
fi

VERSION="${1#v}"   # accept 0.3.0 or v0.3.0
ARM_TARBALL="$2"
X86_TARBALL="$3"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORMULA_FILE="${REPO_ROOT}/Formula/frk.rb"

if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "FAIL: version must look like 1.2.3, got: $1" >&2
  exit 2
fi

for f in "$ARM_TARBALL" "$X86_TARBALL"; do
  [[ -f "$f" ]] || { echo "FAIL: no such file: $f" >&2; exit 2; }
done

# Catch the tarballs being passed the wrong way round or from another version.
[[ "$(basename "$ARM_TARBALL")" == "frk-${VERSION}-aarch64-apple-darwin.tar.gz" ]] ||
  { echo "FAIL: arm64 tarball should be named frk-${VERSION}-aarch64-apple-darwin.tar.gz" >&2; exit 2; }
[[ "$(basename "$X86_TARBALL")" == "frk-${VERSION}-x86_64-apple-darwin.tar.gz" ]] ||
  { echo "FAIL: x86_64 tarball should be named frk-${VERSION}-x86_64-apple-darwin.tar.gz" >&2; exit 2; }

ARM_SHA="$(shasum -a 256 "$ARM_TARBALL" | awk '{print $1}')"
X86_SHA="$(shasum -a 256 "$X86_TARBALL" | awk '{print $1}')"

# Rewrite the two url lines and the sha256 line that follows each one.
TMP="$(mktemp)"
awk -v ver="$VERSION" -v arm="$ARM_SHA" -v x86="$X86_SHA" '
  /url ".*aarch64-apple-darwin\.tar\.gz"/ {
    sub(/download\/v[^\/]+\/frk-[^-]+-/, "download/v" ver "/frk-" ver "-"); next_sha = arm
  }
  /url ".*x86_64-apple-darwin\.tar\.gz"/ {
    sub(/download\/v[^\/]+\/frk-[^-]+-/, "download/v" ver "/frk-" ver "-"); next_sha = x86
  }
  /^ *sha256 "/ && next_sha != "" {
    sub(/sha256 "[^"]*"/, "sha256 \"" next_sha "\""); next_sha = ""
  }
  { print }
' "$FORMULA_FILE" > "$TMP"
cat "$TMP" > "$FORMULA_FILE"   # keep the file's permissions (mktemp makes 600)
rm -f "$TMP"

echo "Updated Formula/frk.rb to ${VERSION}"
echo "  arm64:  ${ARM_SHA}"
echo "  x86_64: ${X86_SHA}"
echo "Next: ./frk-formula-test.sh (needs the v${VERSION} release assets to be public)"
