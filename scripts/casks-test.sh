#!/bin/bash
# Smoke test the casks in Casks/: style, audit, install, app version and bundle ID checks
# and uninstall. Tests every cask, or only the ones named.
#
# Meant for CI's macOS runner (.github/workflows/test.yml), not your own Mac.
# If it is run on one anyway, it never zaps, and it skips anything that is
# already installed, so it only removes what it installed itself.
#
# Usage: scripts/casks-test.sh [cask...]
# Example:
#   scripts/casks-test.sh                # every cask
#   scripts/casks-test.sh telecue        # only this one
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
REPO_ROOT="$PWD"
TAP="repasscloud/tap"

ALL=()
for f in Casks/*.rb; do
  [[ -f "$f" ]] && ALL+=("$(basename "$f" .rb)")
done
[[ ${#ALL[@]} -gt 0 ]] || { echo "FAIL: no casks in Casks/" >&2; exit 1; }

# Check every name before touching anything.
if [[ $# -eq 0 ]]; then NAMES=("${ALL[@]}"); else NAMES=("$@"); fi
for name in "${NAMES[@]}"; do
  for known in "${ALL[@]}"; do [[ "$name" == "$known" ]] && continue 2; done
  echo "FAIL: no such cask: $name (available: ${ALL[*]})" >&2
  exit 2
done

[[ "$(uname -s)" == Darwin ]] || { echo "FAIL: this test needs macOS" >&2; exit 1; }
if [[ "${CI:-}" != true ]]; then
  echo "WARNING: this test is meant for CI, not your own Mac." >&2
fi
if [[ -n "$(git status --porcelain -- Casks)" ]]; then
  echo "WARNING: Casks/ has uncommitted changes; only committed ones are tested." >&2
fi

export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
export HOMEBREW_NO_AUTOREMOVE=1   # leave unrelated packages alone

TAP_DIR="$(brew --repository "$TAP")"
BACKUP="$(mktemp -d)"
TAPPING=""      # set while the tap points at this checkout
INSTALLING=""   # the package this run is installing, until it is uninstalled

CASKROOM="$(brew --caskroom)"
caskroom() { echo "$CASKROOM/$1"; }
app_path() { echo "/Applications/$(sed -nE 's/^ *app "([^"]+)".*/\1/p' "Casks/$1.rb")"; }
already_installed() {
  local app
  app="$(app_path "$1")"
  [[ -d "$(caskroom "$1")" || ( "$app" == *.app && -e "$app" ) ]]
}
plist_value() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist"; }

remove_installed() {
  [[ -n "$INSTALLING" ]] || return 0
  local name="$INSTALLING"
  INSTALLING=""
  [[ -d "$(caskroom "$name")" ]] || return 0
  echo "==> $name: brew uninstall"
  brew uninstall --cask "$TAP/$name"
}

cleanup() {
  remove_installed || echo "WARNING: could not uninstall a test package" >&2
  if [[ -n "$TAPPING" ]]; then rm -rf "$TAP_DIR"; fi
  if [[ -d "$BACKUP/tap" ]]; then
    echo "==> restoring $TAP"
    mv "$BACKUP/tap" "$TAP_DIR"
  fi
  rmdir "$BACKUP" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT TERM

echo "==> pointing $TAP at this checkout"
# An existing tap is moved aside, not untapped: brew untap also uninstalls the
# packages that came from the tap.
if [[ -d "$TAP_DIR" ]]; then mv "$TAP_DIR" "$BACKUP/tap"; fi
TAPPING=1
# HOMEBREW_DEVELOPER skips brew's readall check on tap, which can reject valid
# macOS-only definitions with "formula requires at least a URL".
HOMEBREW_DEVELOPER=1 brew tap --custom-remote "$TAP" "$REPO_ROOT"
# Homebrew refuses to load packages from an untrusted tap.
if [[ "${CI:-}" == true ]]; then brew trust --tap "$TAP"; fi

# Run a labelled command: step <label> <command...>
step() {
  echo "==> $name: $1"
  shift
  "$@" || { echo "FAIL: $name: $*" >&2; return 1; }
}

# Called from an if, where set -e has no effect, so every step returns on failure.
test_package() {
  local name="$1" app version actual id
  app="$(app_path "$name")"
  [[ "$app" == *.app ]] || { echo "FAIL: no app in Casks/$name.rb" >&2; return 1; }
  step "brew style" brew style --cask "$TAP/$name" || return 1
  step "brew audit" brew audit --cask --online "$TAP/$name" || return 1
  INSTALLING="$name"
  step "brew install" brew install --cask --appdir=/Applications "$TAP/$name" || return 1
  step "app is installed" test -d "$app" || return 1

  echo "==> $name: version and bundle ID"
  version="$(sed -nE 's/^ *version "([^"]+)".*/\1/p' "Casks/$name.rb")"
  actual="$(plist_value "$app" CFBundleShortVersionString)" || return 1
  if [[ "$actual" != "$version" ]]; then
    echo "FAIL: cask declares '$version' but $app reports '$actual'" >&2
    return 1
  fi
  # The cask names the bundle ID in its zap paths.
  id="$(plist_value "$app" CFBundleIdentifier)" || return 1
  if ! grep -qF "/$id.plist" "Casks/$name.rb"; then
    echo "FAIL: bundle ID $id does not match the zap paths in Casks/$name.rb" >&2
    return 1
  fi

  remove_installed || return 1
  step "app is gone" test ! -e "$app" || return 1
}

PASSED="" FAILED="" SKIPPED=""
for name in "${NAMES[@]}"; do
  file="Casks/$name.rb"
  if [[ "$(uname -m)" != arm64 ]] && grep -q '^ *depends_on arch: :arm64' "$file"; then
    echo "==> $name: SKIPPED, needs Apple Silicon"
    SKIPPED="$SKIPPED $name"
  elif already_installed "$name"; then
    echo "==> $name: SKIPPED, already installed"
    SKIPPED="$SKIPPED $name"
  elif test_package "$name"; then
    PASSED="$PASSED $name"
  else
    remove_installed || true
    FAILED="$FAILED $name"
  fi
done

echo
echo "passed:${PASSED:- none}"
echo "failed:${FAILED:- none}"
echo "skipped:${SKIPPED:- none}"
[[ -z "$FAILED" ]]
