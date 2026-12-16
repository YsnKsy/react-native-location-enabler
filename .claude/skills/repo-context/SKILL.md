---
name: repo-context
description: Establishes the exact repository scope, changed-file classification, protected paths and applicable reviewers for every repository skill. Use internally before a branch, PR, release or validation workflow.
disable-model-invocation: true
argument-hint: '[base branch, default master]'
---

# Repository context

Base: `${ARGUMENTS:-master}`.

Collect the complete scope before classifying changes:

```sh
git status --short
git branch --show-current
git diff --name-only HEAD
git diff --cached --name-only
git diff --name-only "<base>...HEAD"
git log --oneline "<base>..HEAD"
git worktree list
```

Union committed, staged, unstaged and untracked paths. Never assume a
clean tree or silently use `master` in detached-HEAD state.

## Protected paths

Never edit by hand (hooks refuse it; `.claude/hooks/protected-paths.sh`):

- `lib/**` (bob build output: `yarn prepare`)
- `yarn.lock`, `example/yarn.lock` (Yarn)
- `example/android/app/debug.keystore`

## Layer classification

| Layer        | Paths                                                                                                                |
| ------------ | -------------------------------------------------------------------------------------------------------------------- |
| android      | `android/**`                                                                                                         |
| js           | `src/**` (types, wrapper, mock, tests)                                                                               |
| example      | `example/**`                                                                                                         |
| ci           | `.github/**`, `scripts/**`                                                                                           |
| claude       | `.claude/**`, `CLAUDE.md`, `AGENTS.md`, `.mcp.json`                                                                  |
| docs         | `*.md` (goes with any layer)                                                                                         |
| dependencies | `package.json`, lockfiles, Gradle versions (`android/gradle.properties`, `example/android/**/build.gradle`, wrapper) |

## Applicable reviewers

From the single routing table, **Review routing** in
`.claude/skills/README.md` (`yarn -s claude:route` reads changed paths on
stdin and prints the reviewers they select).

Use the shared result format from `.claude/skills/README.md`.
