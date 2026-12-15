# CLAUDE.md

@AGENTS.md

What follows is specific to Claude Code; everything else is in AGENTS.md.

## Skills and reviewers (`.claude/`)

- A new or changed public method across Kotlin → types → wrapper → mock →
  tests → README: `/add-native-method`. Dependency updates: `/bump-deps`.
  Native checks on a device or emulator: `/verify-android`. A red CI run:
  `/ci-triage`. Cutting a release: `/release`.
- Which read-only reviewer (`.claude/agents/`) and which checks a change
  needs: the single **Review routing** table in `.claude/skills/README.md`
  (paths → reviewers, plus behaviors paths cannot show). `/pre-pr` applies
  it to the branch and reports go/no-go (on GO it records HEAD for
  `guard-pr.sh`). Implementers: `react-native-expert` (TS/React),
  `kotlin-android-expert` (Kotlin module), `test-validator`,
  `sonarqube-warning-fixer`; one at a time in the checkout.
- `.mcp.json` shares context7 (docs: React Native, Play Services
  location, Kotlin coroutines) with every contributor.
  `.claude/settings.json` enables the `typescript-lsp` and `kotlin-lsp`
  plugins.

## Parallel work

- One session in the main checkout orchestrates: implementation agents run
  one at a time there; read-only reviewers in parallel. A second,
  independent task goes to `claude -w <slug>` (`.claude/worktrees/<slug>`,
  branch `worktree-<slug>`, from `master`), then `yarn bootstrap`.
- Never in parallel: lockfile changes, the example's Gradle setup, a release.
- Hand-off: `HANDOFF.md` at the worktree root (gitignored; goal, status,
  next steps, decisions), then the PR.

## Hooks (`.claude/hooks/`)

- PreToolUse: `protect-generated.sh` / `guard-bash.sh` refuse edits and
  shell writes to managed paths (one list in `protected-paths.sh`: `lib/`,
  lockfiles, the debug keystore); `guard-bash.sh` also refuses running
  scripts from `node_modules`.
- PreToolUse: `guard-pr.sh` asks before `gh pr create` (or a GitHub MCP
  `create_pull_request`) unless `/pre-pr` recorded a GO for the current
  HEAD (`git rev-parse --git-path claude-pre-pr-pass`, per worktree).
- PreToolUse: `guard-commit.sh` asks before a `git commit` whose files mix
  layers (`commit-layers.sh`: android, js, example, ci, claude; docs go
  with any layer).
- PostToolUse (`Edit`, `Write`, `MultiEdit`): `format-on-edit.sh`
  (Prettier; ktlint for Kotlin when it is on PATH) and `test-related.sh`
  (Jest tests related to an edited `src/` file).
- Stop: `check-api-sync.sh` (a public member missing from the Kotlin
  module, `src/types.ts` or the mock; the event name out of step),
  `check-build.sh` (`tsc` when TypeScript changed; Kotlin is compiled by
  `/verify-android`, not on every turn).
- SessionStart: `session-env.sh` reports missing `node_modules`, Node or
  JDK; `worktree-status.sh` lists worktrees (branch, clean/modified, open
  PR) and the current worktree's `HANDOFF.md`.
- Hooks run under macOS's bash 3.2: no `mapfile` or other bash 4 features
  (`yarn claude:check` runs `bash -n` on each and rejects `mapfile`).
