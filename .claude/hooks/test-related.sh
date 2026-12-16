#!/usr/bin/env bash
# PostToolUse hook (Edit|Write|MultiEdit): after a change to the TypeScript
# layer (src/), run the Jest tests that import the edited file
# (`jest --findRelatedTests`, the repo config, a few seconds). A failure is
# reported back to Claude with exit 2; the edit itself is already done.
set -uo pipefail
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
. "$root/.claude/hooks/changed-files.sh"
cd "$root" || exit 0
[ -x node_modules/.bin/jest ] || exit 0

related=()
while IFS= read -r file; do
  [ -f "$file" ] || continue
  rel="${file#"$root"/}"
  case "$rel" in
    src/*.ts | src/*.tsx) related+=("$rel") ;;
  esac
done < <(hook_changed_files)
[ "${#related[@]}" -gt 0 ] || exit 0

out=$(node_modules/.bin/jest --ci --silent --findRelatedTests "${related[@]}" --passWithNoTests 2>&1)
status=$?
if [ "$status" -ne 0 ]; then
  echo "Jest tests related to the changed files fail:" >&2
  # The summary and the first failures are enough; rerun with
  # `yarn test <file>` for the full output.
  grep -E '●|✕|Expected|Received|Tests:|Test Suites:|error' <<<"$out" | head -40 >&2
  exit 2
fi
exit 0
