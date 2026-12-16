---
name: release
description: Prepare and follow a semantic release of react-native-location-enabler: preview the next version from the commits since the last tag, check that master is green, merge-to-master triggers the Release workflow, verify the npm version and GitHub release. Asks before anything that pushes or mutates GitHub.
disable-model-invocation: true
argument-hint: "[expected version, e.g. 4.2.0]"
---

# Release

semantic-release runs in `.github/workflows/release.yaml` on every push to
`master`: it computes the version from Conventional Commits, publishes to
npm, pushes a `chore(release): x.y.z` commit and a `vX.Y.Z` tag, and
creates the GitHub release. Never run `npm publish` or `yarn release` by
hand.

## 1. Preview

Stop if there are local modifications. Fetching and pulling update local
refs: ask the user first.

```sh
git status --short
git branch --show-current
git fetch origin --tags
git log --oneline "$(git describe --tags --abbrev=0 origin/master)"..origin/master
gh run list --branch master --limit 5
```

From the commits since the last tag, predict the bump: any
`BREAKING CHANGE:` → major, `feat` → minor, `fix`/`perf` → patch, nothing
releasable → no release. Compare with the expected version if given; stop
on a mismatch. Stop if `master` CI is red.

For a major, check that the breaking change is in the commit body
(semantic-release puts it in the notes) and that `README.md` documents the
migration.

## 2. Trigger

The release happens when the releasable commits land on `master` (merge
of the PR). Merging is the user's action: never merge. If the commits are
already on `master` and the run failed, use `/ci-triage`; re-running the
workflow is a GitHub mutation: ask first
(`gh run rerun <id> --failed`).

## 3. Verify

```sh
gh run list --workflow release.yaml --limit 1
gh run watch <run id> --exit-status
git fetch origin --tags && git tag --sort=-v:refname | head -3
gh release view vX.Y.Z
npm view react-native-location-enabler version
```

Do not delete or move a pushed tag, or unpublish a version, without
separate explicit authorization.

Follow `.claude/skills/README.md` for shared scope, mutation, and report requirements.
