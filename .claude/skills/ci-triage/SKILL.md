---
name: ci-triage
description: Use when a GitHub Actions run of react-native-location-enabler failed (Pull Request, Release, CodeQL) or the user pastes a failing check. Fetches the failed jobs' logs with gh, finds the first real error, maps the job to its local command and known causes, reproduces locally when possible, and proposes the fix.
argument-hint: "[run id | PR number | branch] (default: latest run of the current branch)"
---

# Triage a failed CI run

Read-only on GitHub: never re-run, cancel, comment or push unless the user
asks. Local fixes follow the repository's rules (one layer per commit).

## 1. Find the run and its failed jobs

```sh
gh run list --branch "$(git branch --show-current)" --limit 5   # or: gh pr checks <PR>
gh run view <run-id> --json jobs --jq '.jobs[] | select(.conclusion=="failure") | {name, databaseId}'
gh run view <run-id> --log-failed > "<scratchpad>/ci-<run-id>.log"   # save; do not dump it all
```

Detached HEAD: `gh run list --commit "$(git rev-parse HEAD)"`. Search the
saved log (`grep -n -m 20 -E 'error|Error|FAILED|✕|exit code'`) and read
around the **first** error; later errors are usually fallout.

## 2. Map job → cause → local reproduction

| Workflow / job | Local command | Usual causes |
|---|---|---|
| Pull Request `install-test` (matrix os × node) | `yarn install --frozen-lockfile && yarn format && yarn lint && yarn test && yarn prepare` | lockfile out of step with `package.json`; ESLint/Prettier error; failing Jest test; bob/tsc error in `prepare`; a dependency that no longer supports Node 12/14 (engines, syntax); Windows-only path or line-ending issue; 5-minute timeout on a cold install |
| Release `install-test-release` | same, then `yarn release` (semantic-release; dry run: `npx semantic-release --dry-run --no-ci`, needs tokens, ask first) | `NPM_TOKEN` expired or missing; `GITHUB_TOKEN` without contents write; no releasable commit; `@semantic-release/git` asset missing (`android/app/build.gradle` does not exist); tag already exists; stale `node_modules` cache restored |
| CodeQL `analyze` | — | autobuild failure or a new alert: report the alert with file and line; a fix goes through the normal PR path |

Flaky signs: registry timeouts, `macos-latest`/`windows-latest` runner
image changes. Check whether the same job passed on the previous run of
the same commit (`gh run list --commit <sha>`) before blaming the code.

## 3. Reproduce and fix

Run the failed job's local command (only the part that failed). If it
reproduces, propose the smallest fix in the right layer and, if the user
agrees, apply it. If not, say what differs (OS, Node version, cache) and
what evidence points where.

## 4. Report

```
Run <id> (<workflow>, <sha>): <n> failed job(s)
<job>: <first error, one line>  → cause: <…>  [reproduced locally | not reproduced | flaky]
Fix: <change> (layer, commit type) | re-run suggested (flaky)
```

Follow `.claude/skills/README.md` for shared scope, mutation, and report requirements.
