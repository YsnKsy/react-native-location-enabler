#!/usr/bin/env bash
# SessionStart hook: flag, up front, the setup problems that otherwise
# surface halfway through a task:
#  - no node_modules at the root (formatting, related tests and tsc hooks
#    are then off) or in example/ (no Android build);
#  - no Node, or no JDK (the Kotlin module compiles only through
#    example/android with Gradle).
# What it prints on stdout is added to Claude's context. Never fails.
# Bash 3.2 compatible (macOS).
set -uo pipefail

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" 2>/dev/null || exit 0

notes=()
command -v node >/dev/null 2>&1 || notes+=("node not on PATH: yarn test, lint and the hooks need it.")
command -v yarn >/dev/null 2>&1 || notes+=("yarn (1.x, classic) not on PATH.")
if [ ! -d node_modules ]; then
  notes+=("No node_modules: the Prettier, related-Jest and tsc hooks are OFF (they exit without doing anything). Run yarn bootstrap.")
elif [ ! -d example/node_modules ]; then
  notes+=("No example/node_modules: the example app and the Kotlin build (/verify-android) need yarn bootstrap.")
fi
if ! java -version >/dev/null 2>&1; then
  notes+=("No JDK found: compiling the Kotlin module (example/android, ./gradlew) will fail.")
fi

if [ "${#notes[@]}" -gt 0 ]; then
  echo "Development environment:"
  for n in "${notes[@]}"; do echo "- $n"; done
fi
exit 0
