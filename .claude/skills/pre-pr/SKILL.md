---
name: pre-pr
description: Before opening a pull request, run every check CI runs on the layers the branch touches, the Kotlin compile when android/ changed, and the review agents the routing table selects. Reports a go/no-go; never pushes or opens the PR.
disable-model-invocation: true
argument-hint: "[base branch, default master]"
---

# Pre-PR check

Base: `${ARGUMENTS:-master}`. Never push, open the PR or commit unless the
user asks; this skill checks and reports.

## 1. What the branch changes

```sh
git log --oneline <base>..HEAD
git diff --name-only <base>...HEAD; git status --short
```

Classify the changed files with the layers of
`.claude/skills/repo-context/SKILL.md`, and check the commit split (one
layer per commit; docs with their layer). Report commits that mix layers.

## 2. Checks (run what applies; collect every result, do not stop early)

Always (the CI job `install-test`, plus the config check):

```sh
yarn claude:check
yarn format && git diff --exit-code     # CI runs `yarn format`: a diff means unformatted files
yarn lint
yarn typescript
yarn test --ci
yarn prepare
```

`yarn format` rewrites files: run it only on a clean working tree, and
report (do not commit) the files it changed.

Kotlin module or Android Gradle files changed (CI does not build Android:
this is the only compile before review):

```sh
cd example/android && ./gradlew :react-native-location-enabler:compileDebugKotlin --console=plain
```

Behavior changed in Kotlin: the manual checklist of `/verify-android`, or
**not run** with the reason (no device, no Play Services).

Dependencies changed: `yarn bootstrap` must succeed with
`--frozen-lockfile` semantics (lockfile in step with `package.json`).

A check that cannot run here (no JDK, no `example/node_modules`) is
reported as **not run** with the reason, never as passed.

## 3. Review agents (routing table)

Select reviewers with the single routing table, **Review routing** in
`.claude/skills/README.md`: every row whose paths match a changed file
(branch + working tree), plus its "Also when" column read against the
diff. The path part:

```sh
{ git diff --name-only <base>...HEAD; git status --porcelain | sed -E 's/^.. //'; } |
  sort -u | yarn -s claude:route
```

Launch the selected reviewers in parallel, once each, on `<base>...HEAD`
plus the working tree. Relay their findings as they are, most severe
first.

## 4. Conventional Commit and release

A user-facing change must be a `feat`, `fix` or `perf` commit (or carry a
`BREAKING CHANGE:` footer); semantic-release picks the version from it. A
public API change must also be in `README.md` (`docs-sync-reviewer`
checks it).

## 5. Report

```
Pre-PR <branch> vs <base>: GO | NO-GO
Checks:  ✓ claude:check ✓ format ✓ lint ✓ typescript ✓ test ✓ prepare  – kotlin compile (not run: no JDK)
Agents:  native-module-reviewer: 0 blocking, 1 minor …
Commits: ok | <sha> mixes android and js
Fix before opening the PR: …
```

NO-GO if a check failed, an agent reported a blocking finding, or the
release-relevant Conventional Commit classification is wrong.

On **GO only**, record the commit that passed, so the `guard-pr.sh` hook
lets `gh pr create` through without asking (the file lives in the
worktree's git directory, never in the tree; list it under `Mutations`):

```sh
git rev-parse HEAD > "$(git rev-parse --git-path claude-pre-pr-pass)"
```

A GO with uncommitted changes in scope is not a GO for HEAD: commit
first, or report NO-GO.

Follow `.claude/skills/README.md` for shared scope, mutation, and report requirements.
