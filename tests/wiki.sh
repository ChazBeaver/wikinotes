#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'
# The `w` command against a fixture notes repository with a local bare remote.
# Uses its own Git configuration; the real notes, remote, and HOME are untouched.
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
export GIT_CONFIG_GLOBAL="$fixture/gitconfig" GIT_CONFIG_NOSYSTEM=1 EDITOR=true
unset GIT_EDITOR
printf '[user]\n\tname = Fixture\n\temail = fixture@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$GIT_CONFIG_GLOBAL"

notes="$fixture/notes-repo"
mkdir -p "$notes/scripts" "$notes/docs/git" "$notes/examples/bash" "$notes/notes/projects"
cp "$repo/scripts/wiki.sh" "$notes/scripts/"
printf '# Rebase\n\nUse rebase to tidy history.\n' > "$notes/docs/git/git-rebase-overview.md"
printf '# Loops\n\nfor item in list\n' > "$notes/examples/bash/bash-loops-snippets.md"
printf '# Plan\n\nA private rebase reminder.\n' > "$notes/notes/projects/plan.md"
git init -q --bare "$fixture/remote.git"
git -C "$notes" init -q
git -C "$notes" add -A
git -C "$notes" commit -q -m 'chore: start'
git -C "$notes" remote add origin "$fixture/remote.git"
git -C "$notes" push -q -u origin main
w() { bash "$notes/scripts/wiki.sh" "$@"; }

# Pickers: notes/ only when asked for.
[[ "$(w --list)" == $'docs/git/git-rebase-overview.md\nexamples/bash/bash-loops-snippets.md' ]] || fail 'default picker list is wrong'
w all --list | grep -Fxq 'notes/projects/plan.md' || fail 'w all did not include notes/'
# Content search, with and without notes/, and a clear miss.
[[ "$(w search rebase --list | cut -d: -f1 | sort -u)" == 'docs/git/git-rebase-overview.md' ]] || fail 'search looked outside docs/ and examples/'
w search all rebase --list | cut -d: -f1 | grep -Fxq 'notes/projects/plan.md' || fail 'search all did not include notes/'
w search rebase --list | grep -Eq '^docs/git/git-rebase-overview.md:[0-9]+:' || fail 'search results carry no line number'
if w search zzz-not-there --list > "$fixture/miss" 2>&1; then fail 'a miss reported success'; fi
grep -q 'No match' "$fixture/miss" || fail 'a miss was not explained'
if w search > /dev/null 2>&1; then fail 'search without text was accepted'; fi

# Quick capture: a dated file in notes/inbox, created once.
today="$(date +%Y-%m-%d)"
[[ "$(w new 'Pi cluster: first ideas!')" == "notes/inbox/$today-pi-cluster-first-ideas.md" ]] || fail 'unexpected new-note path'
grep -Fxq '# Pi cluster: first ideas!' "$notes/notes/inbox/$today-pi-cluster-first-ideas.md" || fail 'new note has no title'
printf 'kept\n' >> "$notes/notes/inbox/$today-pi-cluster-first-ideas.md"
w new 'Pi cluster: first ideas!' > /dev/null
grep -Fxq kept "$notes/notes/inbox/$today-pi-cluster-first-ideas.md" || fail 'an existing note was overwritten'
[[ "$(w new)" == "notes/inbox/$today.md" ]] || fail 'untitled capture did not use the daily file'
if w new '!!!' > /dev/null 2>&1; then fail 'a title with no letters was accepted'; fi

# Save: one step commits everything and reaches the remote.
w status | grep -q 'notes/inbox' || fail 'status did not show unsaved notes'
w save > "$fixture/save" 2>&1 || { cat "$fixture/save"; fail 'save failed'; }
grep -q 'Saved and pushed' "$fixture/save" || fail 'save did not report the push'
[[ -z "$(git -C "$notes" status --short)" ]] || fail 'save left uncommitted files'
[[ "$(git -C "$notes" rev-parse HEAD)" == "$(git -C "$fixture/remote.git" rev-parse main)" ]] || fail 'the remote did not receive the commit'
git -C "$notes" log -1 --format=%s | grep -Eq '^chore\(notes\): save [0-9]{4}-[0-9]{2}-[0-9]{2} ' || fail 'default save message is not dated'
w save > "$fixture/save" 2>&1
grep -q 'Nothing new to commit' "$fixture/save" || fail 'a second save invented a commit'
# A change made on another machine is pulled in before pushing.
git clone -q "$fixture/remote.git" "$fixture/other"
printf 'from elsewhere\n' > "$fixture/other/docs/git/elsewhere.md"
git -C "$fixture/other" add -A && git -C "$fixture/other" commit -q -m 'docs: elsewhere' && git -C "$fixture/other" push -q
printf 'local\n' >> "$notes/notes/projects/plan.md"
w save 'docs: local note' > "$fixture/save" 2>&1 || { cat "$fixture/save"; fail 'save after a remote change failed'; }
[[ -e "$notes/docs/git/elsewhere.md" ]] || fail 'save did not pull the other machine'"'"'s change'
git -C "$notes" log -1 --format=%s | grep -Fxq 'docs: local note' || fail 'a custom save message was not used'
# A refused commit (for example by the secret guard) pushes nothing.
mkdir -p "$fixture/hooks"
printf '#!/bin/sh\nexit 1\n' > "$fixture/hooks/pre-commit"; chmod +x "$fixture/hooks/pre-commit"
git config --file "$GIT_CONFIG_GLOBAL" core.hooksPath "$fixture/hooks"
before="$(git -C "$fixture/remote.git" rev-parse main)"
printf 'blocked\n' >> "$notes/notes/projects/plan.md"
if w save > "$fixture/save" 2>&1; then fail 'save succeeded although the commit was refused'; fi
grep -q 'refused' "$fixture/save" || fail 'a refused commit was not explained'
[[ "$(git -C "$fixture/remote.git" rev-parse main)" == "$before" ]] || fail 'a refused commit was pushed'

w help | grep -q 'w save' || fail 'help is missing'
if w bogus > /dev/null 2>&1; then fail 'an unknown command was accepted'; fi
printf '%s\n' 'PASS: w pickers, content search, quick capture, one-step save, pulls, and refused commits'
