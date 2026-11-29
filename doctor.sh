#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'
[[ $# == 0 ]] || { printf '%s\n' 'Usage: ./doctor.sh' >&2; exit 2; }
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$ROOT/lib/registration.sh"
if ! check_registration "$ROOT" "${DOTFILES_REGISTRY_FILE:-$HOME/.dotfiles-env.sh}"; then
  printf '%s\n' 'Registration is missing or stale; run ./install.sh.' >&2
  exit 1
fi
# The w and wiki-lite pickers need fzf; an editor is only needed to open a result.
if ! command -v fzf >/dev/null 2>&1; then
  printf '%s\n' 'fzf is not installed, so the w search cannot run. Install fzf (Appdots provides it: ./install.sh lite).' >&2
  exit 1
fi
if ! command -v "${EDITOR:-nvim}" >/dev/null 2>&1 && ! command -v vi >/dev/null 2>&1; then
  printf '%s\n' 'Note: no editor found (EDITOR, nvim, or vi); w can search but not open a file.'
fi
printf '%s\n' 'All checks passed (registration and search tools).'
