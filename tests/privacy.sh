#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'
# docs/, examples/, and notes/ must not identify the user or their machine. The
# identifiers are read from this machine at run time, so none are stored here.
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

# Fixed strings (one per line) that must not appear, ignoring case: login,
# Git name and email, and the literal home path. Values under three
# characters and placeholder Git identities are skipped.
identifiers() {
  local value
  for value in "$(id -un 2>/dev/null)" "$HOME" \
    "$(git -C "$repo" config user.name 2>/dev/null)" \
    "$(git -C "$repo" config user.email 2>/dev/null)"; do
    case "${value,,}" in "user name"|username@email.com|/) continue ;; esac
    [[ ${#value} -ge 3 ]] && printf '%s\n' "$value"
  done
  return 0
}

# Print file:line for every hit under the given root's docs/, examples/, and notes/.
# A login is matched as a whole word; MAC addresses other than obvious
# placeholders (all one digit, or AA:BB:CC:DD:EE:FF) always count.
scan() { # root identifiers-file
  local root="$1" ids="$2"
  [[ -d "$root/docs" || -d "$root/examples" || -d "$root/notes" ]] || return 0
  (cd "$root" && {
    [[ -s "$ids" ]] && grep -rnIiwF -f "$ids" docs examples notes 2>/dev/null
    grep -rnIE '([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}' docs examples notes 2>/dev/null \
      | grep -viE '((00|11|AA|FF|XX)[:-]){5}(00|11|AA|FF|XX)|AA[:-]BB[:-]CC[:-]DD[:-]EE[:-]FF'
  }) || true
}

# The scanner itself: a planted login, home path, and MAC must be found, and
# placeholders must not be.
mkdir -p "$fixture/notes/docs/x" "$fixture/notes/examples"
printf 'ownerlogin\n/home/ownerlogin\n' > "$fixture/ids"
printf 'Owner = "OwnerLogin"\n' > "$fixture/notes/docs/x/a.md"
printf 'cd /home/ownerlogin/src\n' > "$fixture/notes/docs/x/b.md"
printf 'connect 12:34:56:78:9A:BC\n' > "$fixture/notes/examples/c.md"
printf 'Owner = "your-name"\nconnect AA:BB:CC:DD:EE:FF or 00:00:00:00:00:00\nownerlogins\n' \
  > "$fixture/notes/docs/x/ok.md"
hits="$(scan "$fixture/notes" "$fixture/ids")"
for file in docs/x/a.md docs/x/b.md examples/c.md; do
  grep -q "^$file:" <<< "$hits" || fail "scanner missed $file"
done
if grep -q '^docs/x/ok.md:' <<< "$hits"; then fail "scanner flagged placeholders: $hits"; fi

# The real repository.
identifiers > "$fixture/real-ids"
hits="$(scan "$repo" "$fixture/real-ids")"
[[ -z "$hits" ]] || fail "identifying details in docs/, examples/, or notes/ (replace with placeholders):
$(cut -c1-160 <<< "$hits")"
printf '%s\n' 'PASS: docs/, examples/, and notes/ hold no login, Git identity, home path, or MAC address'
