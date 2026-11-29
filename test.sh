#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'
# Run every isolated fixture suite under tests/. Nothing is installed and the
# real registry is not touched. A failed suite does not stop the others.
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
[[ $# -eq 0 ]] || { printf '%s\n' 'Usage: ./test.sh' >&2; exit 64; }
shopt -s nullglob
suites=("$root"/tests/*.sh)
(( ${#suites[@]} )) || { printf '%s\n' 'No test suites found in tests/' >&2; exit 1; }
result=0
for suite in "${suites[@]}"; do
  printf 'Running: %s\n' "$(basename "$suite")"
  bash "$suite" || result=1
done
if (( result == 0 )); then
  printf 'All %s test suites passed.\n' "${#suites[@]}"
else
  printf '%s\n' 'One or more test suites failed.' >&2
fi
exit "$result"
