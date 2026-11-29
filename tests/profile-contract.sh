#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'
# The shared installer options: one "full" profile, no groups, and nothing
# changed by --list or by a rejected request. Uses an explicit registry and
# state directory; HOME is untouched.
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
export DOTFILES_REGISTRY_FILE="$fixture/registry" XDG_STATE_HOME="$fixture/state"
expect() {
  local expected="$1" status=0; shift
  "$repo/install.sh" "$@" > "$fixture/output" 2>&1 || status=$?
  [[ "$status" == "$expected" ]] || { cat "$fixture/output" >&2; fail "exit $status, expected $expected: $*"; }
}
expect 0 --list
[[ "$(cat "$fixture/output")" == $'default\tfull\nprofile\tfull\t' ]] || fail 'unexpected --list output'
expect 2 --check --profile lite
expect 2 --check --with devops
expect 2 --non-interactive --profile lite
expect 2 --non-interactive --without anything
[[ ! -e "$fixture/registry" ]] || fail 'a rejected request changed the registry'
# Word forms map onto the same options.
expect 0 list
[[ "$(cat "$fixture/output")" == $'default\tfull\nprofile\tfull\t' ]] || fail 'unexpected list output'
expect 2 lite
expect 2 full --check --with devops
[[ ! -e "$fixture/registry" ]] || fail 'a rejected word request changed the registry'
if [[ "$(uname -s)" == Linux ]]; then
  expect 0 check
  expect 0 full
  [[ -s "$fixture/registry" ]] || fail 'the manual full form did not register the checkout'
  expect 0 full --non-interactive
  expect 0 --check --profile full
  expect 0 --non-interactive --profile full
  [[ -s "$fixture/registry" ]] || fail 'the full profile did not register the checkout'
fi
printf '%s\n' 'PASS: shared installer options, single full profile, and rejected requests'
