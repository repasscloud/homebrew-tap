#!/bin/bash
# Smoke test for the telecue cask. Run from inside the tap repo root.
set -euo pipefail

CASK="telecue"
TAP="repasscloud/tap"
TAP_CASK="${TAP}/${CASK}"
TAP_REMOTE_URL="${TAP_REMOTE_URL:-git@github.com:repasscloud/homebrew-tap.git}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

restore_tap() {
  # CI runners are thrown away after the job, and have no SSH key for the
  # remote, so there is nothing to restore there.
  if [[ "${CI:-}" == "true" ]]; then return 0; fi
  echo "==> restoring $TAP to normal remote"
  brew untap "$TAP" 2>/dev/null || true
  brew tap "$TAP" "$TAP_REMOTE_URL"
}
trap restore_tap EXIT

echo "==> pointing $TAP at local checkout"
brew untap "$TAP" 2>/dev/null || true
# HOMEBREW_DEVELOPER skips brew's multi-arch readall check on tap, which is
# flaky/order-dependent for macOS-only (on_macos-only) formulae/casks and can
# reject perfectly valid definitions with "formula requires at least a URL".
HOMEBREW_DEVELOPER=1 brew tap --custom-remote "$TAP" "$REPO_ROOT"
# Homebrew refuses to load formulae and casks from an untrusted tap. Locally
# you trust it once by hand; a fresh CI runner has to do it each time.
if [[ "${CI:-}" == "true" ]]; then brew trust --tap "$TAP"; fi

echo "==> brew style"
brew style --cask "$TAP_CASK"

echo "==> brew audit"
brew audit --cask --online "$TAP_CASK"

echo "==> brew install"
brew install --cask "$TAP_CASK"

APP="/Applications/TeleCue.app"

# The app isn't codesigned/notarized yet, so Gatekeeper would otherwise
# refuse to launch it. Homebrew's --no-quarantine install flag no longer
# exists, so strip the quarantine attribute manually.
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

echo "==> verifying app is installed"
if [[ ! -d "$APP" ]]; then
  echo "FAIL: $APP not found after install"
  exit 1
fi

echo "==> verifying bundle identifier"
BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
if [[ "$BUNDLE_ID" != "com.repasscloud.TeleCue" ]]; then
  echo "FAIL: expected bundle id com.repasscloud.TeleCue, got $BUNDLE_ID"
  exit 1
fi

echo "==> verifying bundle version"
CASK_VERSION=$(grep -m1 '^\s*version ' "Casks/${CASK}.rb" | sed -E 's/.*version "([^"]+)".*/\1/')
BUNDLE_VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")
if [[ "$BUNDLE_VERSION" != "$CASK_VERSION" ]]; then
  echo "FAIL: cask declares $CASK_VERSION but bundle reports $BUNDLE_VERSION"
  exit 1
fi

echo "==> brew uninstall (with zap)"
brew uninstall --cask --zap "$CASK"

if [[ -d "$APP" ]]; then
  echo "FAIL: $APP still present after uninstall"
  exit 1
fi

echo "All checks passed."
