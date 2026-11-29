#!/usr/bin/env bash
set -euo pipefail
# The `w` command: find, capture, and save notes.
#
#   w                    pick a doc by file name (docs/ and examples/)
#   w all                the same, including your notes/
#   w search TEXT        search inside files, pick a match, open it at that line
#   w search all TEXT    the same, including notes/
#   w new [TITLE]        start a dated note in notes/inbox/ and open it
#   w save [MESSAGE]     commit everything, pull, and push in one step
#   w status             what has changed and not been saved yet
#   w help               this text
#
# Needs fzf for the pickers. Uses ripgrep for search when present, else grep.
# Add --list to a picker command to print the candidates instead of opening one.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Neovim when present, otherwise vi, unless EDITOR says otherwise.
OPEN_WITH="${EDITOR:-nvim}"
command -v "$OPEN_WITH" >/dev/null 2>&1 || OPEN_WITH=vi

usage() { sed -n '3,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
die() { printf '%s\n' "$*" >&2; exit 1; }
need_fzf() { command -v fzf >/dev/null 2>&1 || die 'fzf is not installed (Appdots provides it: ./install.sh lite).'; }

# Folders that are searched: docs/ and examples/, plus notes/ when asked.
folders() {
  local name
  for name in docs examples; do [[ ! -d "$ROOT_DIR/$name" ]] || printf '%s\n' "$name"; done
  [[ "$1" != all || ! -d "$ROOT_DIR/notes" ]] || printf '%s\n' notes
}

pick_file() { # SCOPE LIST
  local scope="$1" list="$2" candidates file
  candidates="$(cd "$ROOT_DIR" && folders "$scope" | while IFS= read -r dir; do find "$dir" -type f \( -name '*.md' -o -name '*.txt' \); done | sort)"
  [[ -n "$candidates" ]] || die 'No notes found.'
  if [[ "$list" == true ]]; then printf '%s\n' "$candidates"; return; fi
  need_fzf
  file="$(printf '%s\n' "$candidates" | (cd "$ROOT_DIR" && fzf --prompt='wikinotes > ' --preview 'cat {}' --preview-window=right:60%:wrap))" || return 0
  [[ -z "$file" ]] || "$OPEN_WITH" "$ROOT_DIR/$file"
}

search_text() { # SCOPE LIST TEXT
  local scope="$1" list="$2" text="$3" dirs=() dir matches choice file line
  [[ -n "$text" ]] || die 'Usage: w search [all] TEXT'
  while IFS= read -r dir; do dirs+=("$dir"); done < <(folders "$scope")
  (( ${#dirs[@]} )) || die 'No notes found.'
  if command -v rg >/dev/null 2>&1; then
    matches="$(cd "$ROOT_DIR" && rg --line-number --no-heading --smart-case --color never -- "$text" "${dirs[@]}" || true)"
  else
    matches="$(cd "$ROOT_DIR" && grep -rnIi -- "$text" "${dirs[@]}" || true)"
  fi
  [[ -n "$matches" ]] || { printf 'No match for: %s\n' "$text"; return 1; }
  if [[ "$list" == true ]]; then printf '%s\n' "$matches"; return; fi
  need_fzf
  choice="$(printf '%s\n' "$matches" | (cd "$ROOT_DIR" && fzf --prompt="search: $text > " --delimiter=: --preview 'cat {1}' --preview-window=right:60%:wrap))" || return 0
  [[ -n "$choice" ]] || return 0
  file="${choice%%:*}"; line="${choice#*:}"; line="${line%%:*}"
  "$OPEN_WITH" "+$line" "$ROOT_DIR/$file"
}

new_note() { # TITLE...
  local title="$*" today slug path
  today="$(date +%Y-%m-%d)"
  mkdir -p "$ROOT_DIR/notes/inbox"
  if [[ -z "$title" ]]; then
    path="$ROOT_DIR/notes/inbox/$today.md"
    [[ -e "$path" ]] || printf '# Notes for %s\n\n' "$today" > "$path"
  else
    slug="$(printf '%s' "$title" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]\{1,\}/-/g; s/^-//; s/-$//')"
    [[ -n "$slug" ]] || die 'The title needs at least one letter or number.'
    path="$ROOT_DIR/notes/inbox/$today-$slug.md"
    [[ -e "$path" ]] || printf '# %s\n\n%s\n\n' "$title" "$today" > "$path"
  fi
  printf '%s\n' "${path#"$ROOT_DIR/"}"
  # Open it when someone is at the terminal; scripts just get the path.
  if [[ -t 0 && -t 1 ]]; then "$OPEN_WITH" "$path"; fi
}

save_notes() { # MESSAGE...
  local message="$*"
  cd "$ROOT_DIR"
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die 'This checkout is not a Git repository.'
  git add -A
  if git diff --cached --quiet; then
    printf '%s\n' 'Nothing new to commit.'
  else
    # Your global pre-commit guard still scans this commit for secrets.
    git commit -q -m "${message:-chore(notes): save $(date '+%Y-%m-%d %H:%M')}" || die 'The commit was refused; nothing was pushed. Fix what it reported and run w save again.'
    printf 'Committed: %s\n' "$(git log --oneline -1)"
  fi
  if ! git rev-parse --abbrev-ref '@{upstream}' >/dev/null 2>&1; then
    printf '%s\n' 'This branch has no upstream, so nothing was pulled or pushed.'
    return 0
  fi
  if ! git pull --rebase --quiet; then
    git rebase --abort >/dev/null 2>&1 || true
    die 'Another machine changed the same lines. Your commit is kept locally; run git pull, resolve the conflict, then w save.'
  fi
  git push --quiet || die 'The push failed; your commit is kept locally. Check the connection and run w save again.'
  printf '%s\n' 'Saved and pushed.'
}

list=false
arguments=()
for argument in "$@"; do
  if [[ "$argument" == --list ]]; then list=true; else arguments+=("$argument"); fi
done
set -- ${arguments[@]+"${arguments[@]}"}

case "${1:-}" in
  '') pick_file docs "$list" ;;
  all|-a) pick_file all "$list" ;;
  search|s)
    shift
    if [[ "${1:-}" == all || "${1:-}" == -a ]]; then shift; search_text all "$list" "$*"; else search_text docs "$list" "$*"; fi ;;
  new|n) shift; new_note "$@" ;;
  save) shift; save_notes "$@" ;;
  status) git -C "$ROOT_DIR" status --short --branch ;;
  help|-h|--help) usage ;;
  *) usage >&2; exit 2 ;;
esac
