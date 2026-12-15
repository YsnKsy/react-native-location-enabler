#!/usr/bin/env bash
# Return changed paths from direct file edits or apply_patch hook input.
hook_changed_files() {
  local input root direct patch path abs
  input=$(cat)
  root="${CLAUDE_PROJECT_DIR:-$(pwd)}"

  normalize_path() {
    local value="$1" part out=""
    local absolute=0
    [[ "$value" = /* ]] && absolute=1
    local -a parts
    IFS='/' read -r -a parts <<<"$value"
    for part in "${parts[@]}"; do
      case "$part" in
        "" | .) ;;
        ..)
          if [[ "$out" = */* ]]; then out="${out%/*}"; else out=""; fi
          ;;
        *) out="${out:+$out/}$part" ;;
      esac
    done
    if ((absolute)); then printf '/%s' "$out"; else printf '%s' "$out"; fi
  }

  root=$(normalize_path "$root")
  direct=$(jq -r '.tool_response.filePath // .tool_input.file_path // .tool_input.notebook_path // empty' <<<"$input" 2>/dev/null || true)
  patch=$(jq -r '.tool_input.patch // .tool_input.patch_text // empty' <<<"$input" 2>/dev/null || true)
  if ! jq -e '.tool_input | type == "object"' >/dev/null 2>&1 <<<"$input"; then
    patch="$input"
  fi

  {
    [ -n "$direct" ] && printf '%s\n' "$direct"
    while IFS= read -r path; do
      [ -n "$path" ] && printf '%s\n' "$path"
    done < <(sed -n -E 's/^\*\*\* (Update|Add) File: (.*)$/\2/p' <<<"$patch")
  } | while IFS= read -r path; do
    if [[ "$path" = /* ]]; then abs="$path"; else abs="$root/${path#./}"; fi
    abs=$(normalize_path "$abs")
    case "$abs" in "$root"/*) printf '%s\n' "$abs" ;; esac
  done | awk 'NF && !seen[$0]++'
}
