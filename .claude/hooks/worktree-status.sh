#!/usr/bin/env bash
# SessionStart hook: state of the repository's worktrees, for a session
# that resumes or runs alongside another one (`claude -w <name>`).
#  - every worktree: path, branch, clean or modified, open PR of the branch;
#  - HANDOFF.md of the current worktree (gitignored hand-off note), if any.
# Silent with a single clean worktree and no HANDOFF.md. Read-only on the
# repository and fast: PRs come from a cache in the Git common directory,
# refreshed in the background by `gh` (2 s timeout) when older than
# 10 minutes, so a missing or slow `gh` only omits the PR column.
# What it prints on stdout is added to Claude's context. Never fails.
# Bash 3.2 compatible (macOS): no mapfile, no associative arrays.
set -uo pipefail

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" 2>/dev/null || exit 0
current=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || exit 0

# PR cache: "<branch> <number> <draft>" per line.
cache="$common/claude-open-prs"
if command -v gh >/dev/null 2>&1; then
  stale=1
  if [ -f "$cache" ]; then
    age=$(($(date +%s) - $(stat -f %m "$cache" 2>/dev/null || stat -c %Y "$cache" 2>/dev/null || echo 0)))
    [ "$age" -lt 600 ] && stale=0
  fi
  if [ "$stale" -eq 1 ]; then
    (
      tmp="$cache.$$"
      if command -v timeout >/dev/null 2>&1; then to=(timeout 2); else to=(); fi
      ${to[@]+"${to[@]}"} gh pr list --state open --limit 100 \
        --json headRefName,number,isDraft \
        --jq '.[] | "\(.headRefName) \(.number) \(.isDraft)"' >"$tmp" 2>/dev/null &&
        mv "$tmp" "$cache" || rm -f "$tmp"
    ) </dev/null >/dev/null 2>&1 &
  fi
fi

pr_of() {
  [ -f "$cache" ] || return 0
  awk -v b="$1" '$1 == b { printf " — PR #%s%s", $2, ($3 == "true" ? " (draft)" : ""); exit }' "$cache"
}

lines=()
count=0
dirty_any=0
path=""
branch=""
flush() {
  [ -n "$path" ] || return 0
  [ -d "$path" ] || { path=""; return 0; }
  count=$((count + 1))
  state="clean"
  if [ -n "$(git -C "$path" status --porcelain 2>/dev/null | head -1)" ]; then
    state="modified"
    dirty_any=1
  fi
  mark=""
  [ "$path" = "$current" ] && mark=" (current)"
  label="${branch:-detached}"
  pr=""
  [ -n "$branch" ] && pr=$(pr_of "$branch")
  lines+=("- $path$mark — $label — $state$pr")
  path=""
  branch=""
}
while IFS= read -r line; do
  case "$line" in
    "worktree "*) flush; path="${line#worktree }" ;;
    "branch refs/heads/"*) branch="${line#branch refs/heads/}" ;;
    "") flush ;;
  esac
done < <(git worktree list --porcelain 2>/dev/null)
flush

handoff="$current/HANDOFF.md"
[ "$count" -le 1 ] && [ "$dirty_any" -eq 0 ] && [ ! -f "$handoff" ] && exit 0

echo "Repository worktrees (git worktree list):"
for l in ${lines[@]+"${lines[@]}"}; do echo "$l"; done
if [ -f "$handoff" ]; then
  total=$(wc -l <"$handoff" | tr -d ' ')
  echo
  echo "HANDOFF.md of the current worktree:"
  head -30 "$handoff"
  [ "$total" -gt 30 ] && echo "… ($total lines, the rest in $handoff)"
fi
exit 0
