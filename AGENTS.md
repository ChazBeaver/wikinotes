# Wikinotes agent instructions

Wikinotes is a personal DevOps knowledge base: curated docs, reusable
snippets, and private planning notes, all Markdown, searched with `fzf` and
`ripgrep`. `README.md` explains the layout and naming scheme; this file
covers only what an agent must do differently here.

## Layout and what is searchable

- `docs/<topic>/` holds curated reference material and walkthroughs.
- `examples/<topic>/` holds standalone snippets and command references.
- `docs/runbooks/` holds fixes for problems hit on a real machine, named
  `<topic>-troubleshooting.md`: symptom, dated cause, what was ruled out, a
  Check section, the fix as a script, and a message to paste into an agent.
  Write them for any machine: no hostnames, usernames, home paths, device
  names or addresses, serials, or IPs. Reach the repository through
  `$WIKINOTES_DIR`, and give the user any `sudo` step to run rather than
  running it.
- `notes/` holds personal, dated planning material: study plans, project
  build plans, tooling ideas. `notes/inbox/` is where `w new` puts quick
  captures until they are filed.
- `scripts/wiki.sh` (aliased `w`) is the one command: `w` picks by file name,
  `w search TEXT` searches contents, `w new` captures, `w save` commits,
  pulls, and pushes. By default it covers only `docs/` and `examples/`;
  `notes/` is included only when the user says `all`. Keep that default, and
  do not move a note into `docs/` unless asked; the split is intentional.
- This repository is public, and the user knows it: "personal" means kept out
  of the default search, not secret. Nothing sensitive belongs anywhere in it.

## Boundaries

- Do not run `w save` yourself; it commits and pushes. Do not commit or push unless asked. Leave changes in the working tree and
  offer a Conventional Commit message labeled with the repository name.
- Never write credentials, tokens, or shell history into a note, even as an
  example. Use obvious placeholders such as `<token>`.
- Never write identifying details either: the user's name, login, email,
  hostname, home directory path, MAC addresses, or device model names. Use
  `~`, `$HOME`, `$WIKINOTES_DIR`, or placeholders such as `your-name`.
  `tests/privacy.sh` checks `docs/`, `examples/`, and `notes/` for this machine's
  identifiers and for MAC addresses; never weaken it to make a file pass.
- `install.sh` is the only thing that touches `~/.dotfiles-env.sh`. It
  persists `WIKINOTES_DIR` and the `wikinotes` and `w` aliases and is safe
  to re-run. Do not add aliases anywhere else.

## Conventions

- Every file under `docs/` and `examples/` is named `<topic>-<scope>.md`,
  where `<scope>` is one of the tags listed in `README.md` (`overview`,
  `setup`, `snippets`, `cheatsheet`, and so on). Pick an existing tag before
  inventing one.
- Study plans under `notes/study-plan/` are named
  `<Month>_<DD>_<YYYY>_STUDY_PLAN.md`; a new plan is a new file, not an edit
  to the previous one.
- One topic per file. Prefer a new file over a long appendix to an existing
  one, so `fzf` previews stay useful.
- Write the absolute date when a note refers to "today" or "next week".

## Verify a change

```bash
./test.sh                    # every fixture suite, including the w command
./install.sh                 # after touching install.sh; must print both aliases
bash scripts/wiki.sh --list  # new docs/examples files must appear in the list
```
