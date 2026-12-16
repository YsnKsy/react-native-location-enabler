# Claude skills

All repository skills share these rules.

## Scope

Establish scope exactly before acting:

```sh
git branch --show-current
git status --short
git merge-base HEAD master
git diff --name-only master...HEAD
git diff --name-only
git diff --cached --name-only
```

For a skill with an explicit base branch, use that branch instead of
`master`. In detached-HEAD or unknown-base state, report the limitation
and do not infer a base silently.

## Mutating operations

Never mutate the repository unless the skill explicitly permits it.
Read-only skills must not edit, stage, commit, push, rerun a workflow,
close a PR or create a tag.

Before staging or editing, capture `git status --short` and avoid
unrelated files. Stage only exact paths owned by the skill. Never use
`git add -A`, `git add .`, `git reset --hard` or `git checkout --`.

Ask before installing tools, fetching/pulling remote changes, switching or
creating/pushing branches, staging/committing, merging/opening a PR,
creating/pushing a tag, booting an emulator, or deleting a worktree.

## Result format

Task skills (except the internal `repo-context` helper) end with:

```text
Skill: <name>
Scope: <base/branch/worktree>
Status: PASS | FAIL | PARTIAL | STOPPED
Blocking: <blocking failures or none>
Not run: <check/reason or none>
Mutations: <owned files changed/staged/committed or none>
Next action: <smallest next step>
```

`FAIL` for blocking failures, `PARTIAL` for incomplete environments (no
JDK, no device), `PASS` only for fully verified applicable checks,
`STOPPED` when work stops before completion.

## Evidence and ownership

Review agents use one evidence vocabulary:

- `CONFIRMED`: code trace or command/test result that establishes the finding.
- `LIKELY`: concrete code scenario that was not executed.
- `NOT VERIFIED`: missing base, artifact, device, source or tool evidence.

Agent ownership is exclusive for the same finding:

| Layer                                                                                    | Owner                        |
| ---------------------------------------------------------------------------------------- | ---------------------------- |
| Kotlin module behavior: lifecycle, threads, Play Services, events, Gradle of the library | `native-module-reviewer`     |
| Agreement of Kotlin ↔ types ↔ wrapper ↔ mock: signatures, payloads, constants, semver    | `bridge-consistency-checker` |
| Dependencies, lockfiles, Gradle versions and couplings                                   | `dependency-reviewer`        |
| CI workflows, Dependabot and release automation                                          | `ci-workflow-reviewer`       |
| README, CONTRIBUTING, TSDoc, examples                                                    | `docs-sync-reviewer`         |

An agent may mention hand-off scope, but must not duplicate an owner's
finding.

## Review routing

The single routing table of the repository: `CLAUDE.md`, `/pre-pr` and
the agents point here instead of copying it. A row applies when a changed
file (branch + working tree) matches one of its paths; the reviewers of
every matching row run, once each, on the **actual diff**. The "Also when"
column adds a reviewer for a behavior that paths cannot show: apply it by
reading the diff.

`git diff --name-only <base>...HEAD | yarn -s claude:route` prints the
reviewers the paths select. `yarn claude:check` checks that every reviewer
named here exists in `.claude/agents/`.

| Change                    | Paths                                                                                                                                                                                                                                                                       | Reviewers                                              | Also when                                                             | Required checks                                                                |
| ------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------ | --------------------------------------------------------------------- | ------------------------------------------------------------------------------ |
| Kotlin module             | `android/src/**`, `android/build.gradle`, `android/gradle.properties`                                                                                                                                                                                                       | `native-module-reviewer`, `bridge-consistency-checker` |                                                                       | Kotlin compile (`/verify-android`), manual device checks when behavior changed |
| Public TypeScript API     | `src/types.ts`, `src/index.tsx`, `src/__mocks__/**`                                                                                                                                                                                                                         | `bridge-consistency-checker`, `docs-sync-reviewer`     |                                                                       | `yarn typescript`, `yarn test`, `yarn lint`                                    |
| Other TypeScript          | `src/**`                                                                                                                                                                                                                                                                    |                                                        | a public member, type or event changes → `bridge-consistency-checker` | `yarn typescript`, `yarn test`, `yarn lint`                                    |
| Example app               | `example/src/**`, `example/index.tsx`, `example/android/**`                                                                                                                                                                                                                 |                                                        | build or linking of the module changes → `native-module-reviewer`     | `/verify-android`                                                              |
| Dependencies              | `package.json`, `yarn.lock`, `example/package.json`, `example/yarn.lock`, `android/build.gradle`, `android/gradle.properties`, `example/android/build.gradle`, `example/android/gradle.properties`, `example/android/gradle/wrapper/**`, `example/android/app/build.gradle` | `dependency-reviewer`                                  |                                                                       | `yarn bootstrap`, `yarn test`, `yarn prepare`, Kotlin compile                  |
| CI and release automation | `.github/**`                                                                                                                                                                                                                                                                | `ci-workflow-reviewer`                                 | `release` block of `package.json` changed → `ci-workflow-reviewer`    | `/pre-pr`                                                                      |
| Docs                      | `README.md`, `CONTRIBUTING.md`                                                                                                                                                                                                                                              | `docs-sync-reviewer`                                   |                                                                       | `yarn format` (Prettier over Markdown)                                         |
| Claude config             | `.claude/**`, `CLAUDE.md`, `AGENTS.md`, `.mcp.json`, `scripts/check-claude.mjs`                                                                                                                                                                                             |                                                        |                                                                       | `yarn claude:check`                                                            |

## Implementation agents

Implementation agents complement the read-only reviewers. The main
session runs them **one at a time** in the checkout (hooks active); they
never call another agent.

- `react-native-expert`: TypeScript wrapper, hook, types, mock, example JS.
- `kotlin-android-expert`: the Kotlin module and its Gradle setup.
- `test-validator`: focused Jest coverage, Kotlin compile, device checks.
- `sonarqube-warning-fixer`: behavior-preserving fixes of SonarQube warnings.

The concrete-diff reviews come from the routing table above, through
`/pre-pr` (or the main session), not from an implementer's own judgment.
