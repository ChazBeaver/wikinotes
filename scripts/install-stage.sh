#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
registry="${DOTFILES_REGISTRY_FILE:-$HOME/.dotfiles-env.sh}"

# This repository only registers its checkout, so it has one profile ("full")
# and no optional groups. Accept the shared installer options so callers such
# as Setupdots can treat every repository alike; reject anything else with 2.
validate_request() {
  case "${DOTFILES_INSTALL_PROFILE:-}" in
    ''|full) ;;
    *) printf 'Unknown profile: %s\n' "$DOTFILES_INSTALL_PROFILE" >&2; exit 2 ;;
  esac
  local group old_ifs="$IFS"
  IFS=' '
  for group in ${DOTFILES_INSTALL_WITH:-} ${DOTFILES_INSTALL_WITHOUT:-}; do
    IFS="$old_ifs"
    printf 'Unknown group: %s\n' "$group" >&2; exit 2
  done
  IFS="$old_ifs"
  case "${DOTFILES_INSTALL_PACKAGES:-}" in
    ''|install|check) ;;
    *) printf '%s\n' 'Package mode must be install or check.' >&2; exit 2 ;;
  esac
}

case "${1:-}" in
  list) printf 'default\tfull\nprofile\tfull\t\n' ;;
  preflight)
    validate_request
    [[ "$(id -u)" != 0 ]] || { printf '%s\n' 'Run as the target user, not root.' >&2; exit 4; }
    [[ -w "$(dirname "$registry")" ]] || { printf '%s\n' 'Registry directory is not writable.' >&2; exit 4; }
    for executable in awk mktemp mv; do command -v "$executable" >/dev/null || exit 4; done
    if [[ -e "$registry" && ! -w "$registry" ]]; then printf '%s\n' 'Registry is not writable.' >&2; exit 4; fi
    printf '%s\n' 'Registration prerequisites are ready.' ;;
  install)
    validate_request
    source "$ROOT/install.sh"
    ensure_wikinotes_env "$ROOT" "$registry"
    printf '%s\n' 'Repository registration updated.' ;;
  verify) exec "$ROOT/doctor.sh" ;;
  *) printf '%s\n' 'Expected list, preflight, install, or verify.' >&2; exit 2 ;;
esac
