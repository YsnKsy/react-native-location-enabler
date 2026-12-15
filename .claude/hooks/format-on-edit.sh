#!/usr/bin/env bash
# PostToolUse hook (Edit|Write|MultiEdit): format changed files the way CI
# checks them: Prettier for JS/TS/JSON/Markdown (`yarn format`, eslint
# `prettier/prettier`); ktlint for Kotlin when it is installed (the
# repository has no Kotlin formatter config: ktlint's defaults, and nothing
# at all without it). Paths in .prettierignore are skipped by Prettier.
# A formatter failure (usually a syntax error) is reported back to Claude
# with exit 2; the edit itself is already done.
set -uo pipefail
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
. "$root/.claude/hooks/changed-files.sh"
cd "$root" || exit 0

# No mapfile: macOS ships bash 3.2.
files=()
while IFS= read -r file; do files+=("$file"); done < <(hook_changed_files)
errors=()
for file in ${files[@]+"${files[@]}"}; do
  [ -f "$file" ] || continue
  case "$file" in
    */node_modules/* | */build/* | "$root"/lib/*) continue ;;
    *.ts | *.tsx | *.js | *.jsx | *.json | *.md)
      [ -x node_modules/.bin/prettier ] || continue
      out=$(node_modules/.bin/prettier --write --loglevel warn "$file" 2>&1)
      ;;
    *.kt | *.kts)
      command -v ktlint >/dev/null 2>&1 || continue
      out=$(ktlint --format --relative "$file" 2>&1)
      ;;
    *) continue ;;
  esac
  status=$?
  if [ "$status" -ne 0 ]; then
    errors+=("${file#"$root"/}: $out")
  fi
done

if [ "${#errors[@]}" -gt 0 ]; then
  echo "Formatting failed:" >&2
  printf '%s\n' "${errors[@]}" >&2
  exit 2
fi
exit 0
