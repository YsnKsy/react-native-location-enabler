---
name: ci-triage
description: Use when a GitHub Actions run of react-native-location-enabler failed (Pull Request, Release, CodeQL) or the user pastes a failing check. Fetches the failed jobs' logs with gh, finds the first real error, maps the job to its local command and known causes, reproduces locally when possible, and proposes the fix.
argument-hint: '[run id | PR number | branch] (default: latest run of the current branch)'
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

| Workflow / job                   | Local command                                                                                                                                                                                                                                                    | Usual causes                                                                                                                                                                             |
| -------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Pull Request `js` (Node 22 / 24) | `yarn install --frozen-lockfile --ignore-scripts && yarn format:check && yarn lint && yarn typescript && yarn test && yarn bob build`                                                                                                                            | lockfile out of step with `package.json`; Prettier/ESLint error; tsc error; failing Jest test; a dependency dropping a Node version (engines); a dependency needing its install script   |
| Pull Request `android`           | `yarn --cwd example install --frozen-lockfile && yarn install --frozen-lockfile && (cd example/android && ./gradlew :react-native-location-enabler:compileDebugKotlin)`                                                                                          | Kotlin compile error; React Native API removed (e.g. `currentActivity`); `example/yarn.lock` out of step; Gradle/JDK mismatch (JDK 17)                                                   |
| Release `release`                | `js` without `format:check` (same `--ignore-scripts` install, `HUSKY=0`), then `./node_modules/.bin/semantic-release` (not `yarn release`, which masks package fields as `[secure]`; dry run: `npx semantic-release --dry-run --no-ci`, needs tokens, ask first) | `NPM_TOKEN` expired or missing; missing `permissions`; no releasable commit; tag already exists; npm provenance refused; 2FA `E403` (tag pushed, nothing published: `/release` recovery) |
| CodeQL `analyze`                 | —                                                                                                                                                                                                                                                                | a new alert: report it with file and line; a fix goes through the normal PR path                                                                                                         |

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
