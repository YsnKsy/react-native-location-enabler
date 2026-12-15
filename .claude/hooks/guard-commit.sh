#!/usr/bin/env bash
# PreToolUse hook (Bash): before a `git commit`, check the "one layer per
# commit" convention (AGENTS.md): classify the files the commit takes
# (commit-layers.sh) and, when they mix layers, ask the user to confirm
# instead of committing silently. Not a refusal: a deliberate mix (a
# breaking change fixed across android and js) stays possible.
# Word-based detection of `git commit`, not a shell parser.
set -uo pipefail
. "$(dirname "$0")/commit-layers.sh"

input=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$input")
grep -qE '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+commit([[:space:]]|$)' <<<"$cmd" || exit 0

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cwd=$(jq -r '.cwd // empty' <<<"$input")
cd "${cwd:-$root}" 2>/dev/null || exit 0
top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$top" || exit 0

# `git commit -a` / `--all` also takes every modified tracked file.
if grep -qE -- '(^|[[:space:]])(-[a-zA-Z]*a[a-zA-Z]*|--all)([[:space:]]|$)' <<<"$cmd"; then
  files=$(git diff HEAD --name-only 2>/dev/null)
else
  files=$(git diff --cached --name-only 2>/dev/null)
fi
[ -z "$files" ] && exit 0

layers=()
while IFS= read -r f; do layers+=("$(layer_of "$f")"); done <<<"$files"
mixed=$(mixed_layers "${layers[@]}")
[ -z "$mixed" ] && exit 0

detail=$(while IFS= read -r f; do
  l=$(layer_of "$f")
  [ -n "$l" ] && [ "$l" != docs ] && echo "$l: $f"
done <<<"$files" | sort | head -20)

reason="This commit mixes layers [$mixed], while the convention is one layer per commit (feat(android), feat(js), chore(example), ci:, docs:…). Files:
$detail
Confirm if the mix is intended, otherwise split it with git restore --staged."

jq -n --arg r "$reason" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}'
exit 0
