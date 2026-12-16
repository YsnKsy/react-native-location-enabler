#!/usr/bin/env bash
# Stop hook: before Claude ends its turn, run the CI check that the
# per-edit hooks do not: TypeScript changed → `tsc --noEmit`
# (`yarn typescript`). Only when a file changed since the last successful
# run (a stamp in node_modules/.cache), so an idle turn costs nothing.
# Kotlin is not compiled here (it needs the example's Gradle build, a
# minute or more): /verify-android does it. Failures go back to Claude with
# exit 2, once per turn (stop_hook_active).
set -uo pipefail

input=$(cat)
[ "$(jq -r '.stop_hook_active // false' <<<"$input")" = true ] && exit 0

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
[ -x node_modules/.bin/tsc ] || exit 0

# changed_since <stamp> <pathspec…>: modified or untracked files newer than
# the stamp (all of them when there is no stamp yet).
changed_since() {
  local stamp="$1"
  shift
  local files=()
  while IFS= read -r f; do
    [ -f "$f" ] && files+=("$f")
  done < <(git status --porcelain --untracked-files=all -- "$@" | sed -E 's/^.. //; s/.* -> //')
  [ "${#files[@]}" -eq 0 ] && return 1
  [ -f "$stamp" ] || return 0
  [ -n "$(find "${files[@]}" -newer "$stamp" 2>/dev/null | head -1)" ]
}

ts_stamp=node_modules/.cache/claude-tsc-ok
changed_since "$ts_stamp" 'src' 'example/src' 'example/index.tsx' 'package.json' 'tsconfig*.json' || exit 0

out=$(node_modules/.bin/tsc --noEmit --pretty false 2>&1)
if [ $? -eq 0 ]; then
  mkdir -p node_modules/.cache && touch "$ts_stamp"
  exit 0
fi
{
  echo "Before finishing, fix what CI would reject:"
  echo "- tsc (yarn typescript) fails:"
  grep -E 'error TS' <<<"$out" | head -20
  echo "If the work is intentionally in progress, just tell the user."
} >&2
exit 2
