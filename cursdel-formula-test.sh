#!/bin/bash
# Smoke test for the cursdel formula. Run from inside the tap repo root.
set -euo pipefail

FORMULA="cursdel"
TAP="repasscloud/tap"
TAP_FORMULA="${TAP}/${FORMULA}"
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
# flaky/order-dependent for macOS-only (on_macos-only) formulae and can
# reject a perfectly valid formula with "formula requires at least a URL".
HOMEBREW_DEVELOPER=1 brew tap --custom-remote "$TAP" "$REPO_ROOT"
# Homebrew refuses to load formulae and casks from an untrusted tap. Locally
# you trust it once by hand; a fresh CI runner has to do it each time.
if [[ "${CI:-}" == "true" ]]; then brew trust --tap "$TAP"; fi

echo "==> brew style"
brew style "$TAP_FORMULA"

echo "==> brew audit"
brew audit --online "$TAP_FORMULA"

echo "==> brew install"
brew install "$TAP_FORMULA"

echo "==> verifying binary is installed"
BIN_PATH="$(brew --prefix)/bin/${FORMULA}"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "FAIL: $BIN_PATH not found after install"
  exit 1
fi

echo "==> verifying formula version"
FORMULA_VERSION=$(grep -m1 'v[0-9]\+\.[0-9]\+\.[0-9]\+' "Formula/${FORMULA}.rb" | sed -E 's/.*v([0-9]+\.[0-9]+\.[0-9]+).*/\1/')
BIN_VERSION_OUTPUT="$("$BIN_PATH" --version 2>&1)"
if [[ "$BIN_VERSION_OUTPUT" != *"$FORMULA_VERSION"* ]]; then
  echo "FAIL: formula declares $FORMULA_VERSION but binary reports: $BIN_VERSION_OUTPUT"
  exit 1
fi

echo "==> brew test"
brew test "$FORMULA"

echo "==> brew uninstall"
brew uninstall "$FORMULA"

if [[ -x "$BIN_PATH" ]]; then
  echo "FAIL: $BIN_PATH still present after uninstall"
  exit 1
fi

echo "All checks passed."
