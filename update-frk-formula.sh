#!/bin/bash
# Update Formula/frk.rb to a new release: sets the version in the URL and
# writes the SHA-256 of the tarball. frk is Apple Silicon (aarch64) only.
# Run from inside the tap repo root.
#
# Usage: ./update-frk-formula.sh <version> <aarch64.tar.gz>
# Example:
#   ./update-frk-formula.sh 0.3.0 ~/dist/frk-0.3.0-aarch64-apple-darwin.tar.gz
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "usage: $0 <version> <aarch64.tar.gz>" >&2
  exit 2
fi

VERSION="${1#v}"   # accept 0.3.0 or v0.3.0
TARBALL="$2"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORMULA_FILE="${REPO_ROOT}/Formula/frk.rb"

if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "FAIL: version must look like 1.2.3, got: $1" >&2
  exit 2
fi

[[ -f "$TARBALL" ]] || { echo "FAIL: no such file: $TARBALL" >&2; exit 2; }

# Catch a tarball from another version or architecture.
EXPECTED="frk-${VERSION}-aarch64-apple-darwin.tar.gz"
[[ "$(basename "$TARBALL")" == "$EXPECTED" ]] ||
  { echo "FAIL: tarball should be named $EXPECTED" >&2; exit 2; }

SHA="$(shasum -a 256 "$TARBALL" | awk '{print $1}')"

TMP="$(mktemp)"
awk -v ver="$VERSION" -v sha="$SHA" '
  /^ *url ".*aarch64-apple-darwin\.tar\.gz"/ {
    sub(/download\/v[^\/]+\/frk-[^-]+-/, "download/v" ver "/frk-" ver "-")
  }
  /^ *sha256 "/ { sub(/sha256 "[^"]*"/, "sha256 \"" sha "\"") }
  { print }
' "$FORMULA_FILE" > "$TMP"
cat "$TMP" > "$FORMULA_FILE"   # keep the file's permissions (mktemp makes 600)
rm -f "$TMP"

echo "Updated Formula/frk.rb to ${VERSION}"
echo "  sha256: ${SHA}"
echo "Next: ./frk-formula-test.sh (needs the v${VERSION} release asset to be public)"
