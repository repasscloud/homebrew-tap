#!/bin/bash
# Smoke test the formulae in Formula/: style, audit, install, version check, brew test
# and uninstall. Tests every formula, or only the ones named.
#
# Meant for CI's macOS runner (.github/workflows/test.yml), not your own Mac.
# If it is run on one anyway, it never zaps, and it skips anything that is
# already installed, so it only removes what it installed itself.
#
# Usage: scripts/formula-test.sh [formula...]
# Example:
#   scripts/formula-test.sh                # every formula
#   scripts/formula-test.sh frk bigdl      # only these
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
REPO_ROOT="$PWD"
TAP="repasscloud/tap"

ALL=()
for f in Formula/*.rb; do
  [[ -f "$f" ]] && ALL+=("$(basename "$f" .rb)")
done
[[ ${#ALL[@]} -gt 0 ]] || { echo "FAIL: no formulae in Formula/" >&2; exit 1; }

# Check every name before touching anything.
if [[ $# -eq 0 ]]; then NAMES=("${ALL[@]}"); else NAMES=("$@"); fi
for name in "${NAMES[@]}"; do
  for known in "${ALL[@]}"; do [[ "$name" == "$known" ]] && continue 2; done
  echo "FAIL: no such formula: $name (available: ${ALL[*]})" >&2
  exit 2
done

[[ "$(uname -s)" == Darwin ]] || { echo "FAIL: this test needs macOS" >&2; exit 1; }
if [[ "${CI:-}" != true ]]; then
  echo "WARNING: this test is meant for CI, not your own Mac." >&2
fi
if [[ -n "$(git status --porcelain -- Formula)" ]]; then
  echo "WARNING: Formula/ has uncommitted changes; only committed ones are tested." >&2
fi

export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
export HOMEBREW_NO_AUTOREMOVE=1   # leave unrelated packages alone

TAP_DIR="$(brew --repository "$TAP")"
BACKUP="$(mktemp -d)"
TAPPING=""      # set while the tap points at this checkout
INSTALLING=""   # the package this run is installing, until it is uninstalled

PREFIX="$(brew --prefix)"
CELLAR="$(brew --cellar)"
keg() { echo "$CELLAR/$1"; }
already_installed() { [[ -d "$(keg "$1")" || -e "$PREFIX/bin/$1" ]]; }

remove_installed() {
  [[ -n "$INSTALLING" ]] || return 0
  local name="$INSTALLING"
  INSTALLING=""
  [[ -d "$(keg "$name")" ]] || return 0
  echo "==> $name: brew uninstall"
  brew uninstall --formula "$TAP/$name"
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
  local name="$1" bin="$PREFIX/bin/$1" version output
  step "brew style" brew style "$TAP/$name" || return 1
  step "brew audit" brew audit --formula --online "$TAP/$name" || return 1
  INSTALLING="$name"
  step "brew install" brew install --formula "$TAP/$name" || return 1
  step "binary is installed" test -x "$bin" || return 1

  echo "==> $name: version"
  version="$(sed -nE 's|^ *url ".*/download/v([^/]+)/.*|\1|p' "Formula/$name.rb" | sort -u)"
  output="$("$bin" --version 2>&1)" || { echo "FAIL: $name --version failed: $output" >&2; return 1; }
  if [[ -z "$version" || "$output" != *"$version"* ]]; then
    echo "FAIL: formula declares '$version' but $name reports: $output" >&2
    return 1
  fi

  step "brew test" brew test "$TAP/$name" || return 1
  remove_installed || return 1
  step "binary is gone" test ! -e "$bin" || return 1
}

PASSED="" FAILED="" SKIPPED=""
for name in "${NAMES[@]}"; do
  file="Formula/$name.rb"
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
