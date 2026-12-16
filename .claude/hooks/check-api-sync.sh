#!/usr/bin/env bash
# Stop hook: the public API lives in four places (AGENTS.md, "One contract,
# three places"). When one of them changed in the working tree, check that
# they still agree, by name:
#  - every Kotlin @ReactMethod is declared in LocationEnablerType (src/types.ts);
#  - every LocationEnablerType member is implemented, by Kotlin or by an
#    assignment `LocationEnabler.<name> =` in src/index.tsx;
#  - the Jest mock has exactly the members of LocationEnablerType;
#  - getConstants() keys = the Priority enum keys;
#  - the event name is the same in Kotlin and src/index.tsx.
# Names only, not signatures or behavior (that is bridge-consistency-checker).
# Reports with exit 2, once per turn (stop_hook_active). Bash 3.2.
set -uo pipefail

input=$(cat)
[ "$(jq -r '.stop_hook_active // false' <<<"$input")" = true ] && exit 0

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

kt=android/src/main/java/com/reactnativelocationenabler/LocationEnablerModule.kt
types=src/types.ts
index=src/index.tsx
mock=src/__mocks__/react-native-location-enabler.ts
for f in "$kt" "$types" "$index" "$mock"; do [ -f "$f" ] || exit 0; done
[ -n "$(git status --porcelain -- "$kt" "$types" "$index" "$mock")" ] || exit 0

lines() { printf '%s\n' "$@" | grep -v '^$' | sort -u; }

# Kotlin: the function following each @ReactMethod annotation.
kt_methods=$(awk '/@ReactMethod/ { want = 1; next }
  want && match($0, /fun [A-Za-z0-9_]+/) { print substr($0, RSTART + 4, RLENGTH - 4); want = 0 }' "$kt" | sort -u)
kt_constants=$(grep -oE 'constants\["[A-Za-z0-9_]+"\]' "$kt" | sed -E 's/constants\["(.*)"\]/\1/' | sort -u)
kt_event=$(grep -oE 'EVENT_NAME *= *"[^"]+"' "$kt" | sed -E 's/.*"(.*)"/\1/' | head -1)

# TypeScript: members of `export interface LocationEnablerType { … }`.
ts_members=$(awk '/^export interface LocationEnablerType/ { inside = 1; next }
  inside && /^}/ { inside = 0 }
  inside && match($0, /^  [A-Za-z0-9_]+[(:?]/) { print substr($0, 3, RLENGTH - 3) }' "$types" | sort -u)
ts_priorities=$(awk '/^export enum Priority/ { inside = 1; next }
  inside && /^}/ { inside = 0 }
  inside && match($0, /^  [A-Z0-9_]+/) { print substr($0, 3, RLENGTH - 2) }' "$types" | sort -u)
js_impl=$(grep -oE 'LocationEnabler\.[A-Za-z0-9_]+ *=' "$index" | sed -E 's/LocationEnabler\.([A-Za-z0-9_]+).*/\1/' | sort -u)
js_event=$(grep -oE 'EVENT_NAME *= *.[^'"'"'"]+' "$index" | sed -E "s/.*[\"']//" | head -1)

# Mock: top-level keys of the default export (two-space indent).
mock_members=$(awk '/^export default/ { inside = 1; next }
  inside && /^};/ { inside = 0 }
  inside && match($0, /^  [A-Za-z0-9_]+:/) { print substr($0, 3, RLENGTH - 3) }' "$mock" | sort -u)

msgs=()
not_in() { comm -23 <(lines $1) <(lines $2) | tr '\n' ' '; }

d=$(not_in "$kt_methods" "$ts_members")
[ -n "$d" ] && msgs+=("@ReactMethod not declared in LocationEnablerType ($types): $d")
d=$(not_in "$ts_members" "$kt_methods $js_impl")
[ -n "$d" ] && msgs+=("LocationEnablerType members implemented neither in $kt nor in $index: $d")
d=$(not_in "$ts_members" "$mock_members")
[ -n "$d" ] && msgs+=("missing from the Jest mock ($mock): $d")
d=$(not_in "$mock_members" "$ts_members")
[ -n "$d" ] && msgs+=("in the Jest mock but not in LocationEnablerType: $d")
if [ -n "$kt_constants" ] && [ "$(lines $kt_constants)" != "$(lines $ts_priorities)" ]; then
  msgs+=("getConstants() keys ($(echo $kt_constants)) ≠ Priority enum keys ($(echo $ts_priorities))")
fi
if [ -n "$kt_event" ] && [ -n "$js_event" ] && [ "$kt_event" != "$js_event" ]; then
  msgs+=("event name differs: Kotlin \"$kt_event\", $index \"$js_event\"")
fi

[ "${#msgs[@]}" -eq 0 ] && exit 0
{
  echo "The public API is out of step between Kotlin, types, wrapper and mock:"
  for m in "${msgs[@]}"; do echo "- $m"; done
  echo "See AGENTS.md (Adding or changing a public method). If the work is intentionally in progress, just tell the user."
} >&2
exit 2
