#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|MultiEdit|NotebookEdit|apply_patch): refuse edits
# to files that a tool regenerates.
set -euo pipefail
. "$(dirname "$0")/protected-paths.sh"

input=$(cat)
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
normalize_path() {
  local p="$1" part out=""
  local absolute=0
  [[ "$p" = /* ]] && absolute=1
  local -a parts
  IFS='/' read -r -a parts <<< "$p"
  for part in "${parts[@]}"; do
    case "$part" in
      ""|.) ;;
      ..)
        if [[ "$out" = */* ]]; then out="${out%/*}"; else out=""; fi
        ;;
      *) out="${out:+$out/}$part" ;;
    esac
  done
  if (( absolute)); then
    printf '/%s' "$out"
  else
    printf '%s' "$out"
  fi
}

root=$(normalize_path "$root")
files=()
patch_text=""
if jq -e '.tool_input | type == "object"' >/dev/null 2>&1 <<<"$input"; then
  file=$(jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' <<<"$input")
  [ -n "$file" ] && files+=("$file")
  patch_text=$(jq -r '.tool_input.patch // .tool_input.patch_text // empty' <<<"$input")
else
  patch_text="$input"
fi

if [ -n "$patch_text" ]; then
  while IFS= read -r patch_file; do
    [ -n "$patch_file" ] && files+=("$patch_file")
  done < <(printf '%s\n' "$patch_text" | sed -n -E 's/^\*\*\* (Update|Add|Delete) File: (.*)$/\2/p')
fi

if [ "${#files[@]}" -gt 0 ]; then
  for file in "${files[@]}"; do
    [ -n "$file" ] || continue
    if [[ "$file" = /* ]]; then
      abs="$file"
    else
      abs="$root/$file"
    fi
    abs=$(normalize_path "$abs")
    case "$abs" in
      "$root"/*) rel="${abs#"$root"/}" ;;
      *) continue ;;
    esac
    reason=$(protected_reason "$rel")
    if [ -n "$reason" ]; then
      echo "Edit blocked: $rel is $reason" >&2
      exit 2
    fi
  done
fi
exit 0
