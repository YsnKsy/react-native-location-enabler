#!/usr/bin/env bash
# PreToolUse hook (Bash `gh pr create`, GitHub MCP create_pull_request):
# before opening a pull request, require a GO of `/pre-pr` on the current
# HEAD. `/pre-pr` records the commit it passed in the worktree's own git
# directory (`git rev-parse --git-path claude-pre-pr-pass`: per worktree,
# never committed). No record, or one for another commit → ask the user,
# never refuse: they may open a draft PR on purpose.
# Word-based detection of `gh pr create`, not a shell parser.
set -uo pipefail

input=$(cat)
tool=$(jq -r '.tool_name // empty' <<<"$input")
case "$tool" in
  Bash)
    cmd=$(jq -r '.tool_input.command // empty' <<<"$input")
    grep -qE '(^|[;&|[:space:]])gh[[:space:]]+pr[[:space:]]+create([[:space:]]|$)' <<<"$cmd" || exit 0
    ;;
  *create_pull_request) ;;
  *) exit 0 ;;
esac

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cwd=$(jq -r '.cwd // empty' <<<"$input")
cd "${cwd:-$root}" 2>/dev/null || exit 0
head=$(git rev-parse HEAD 2>/dev/null) || exit 0
marker=$(git rev-parse --git-path claude-pre-pr-pass 2>/dev/null) || exit 0

passed=""
[ -f "$marker" ] && passed=$(head -n 1 "$marker" 2>/dev/null | tr -d '[:space:]')
[ "$passed" = "$head" ] && exit 0

if [ -z "$passed" ]; then
  why="no passing /pre-pr is recorded for this worktree"
else
  why="the last passing /pre-pr was on ${passed:0:12}, HEAD is ${head:0:12}"
fi
reason="Opening a PR without a /pre-pr GO on the current HEAD: $why. Run /pre-pr first, or confirm the PR is wanted as is (a draft, for example)."

jq -n --arg r "$reason" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}'
exit 0
