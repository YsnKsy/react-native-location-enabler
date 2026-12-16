---
name: bridge-consistency-checker
description: Checks that the public API of react-native-location-enabler agrees across its layers for what the branch changes: Kotlin @ReactMethod signatures and getConstants() ↔ LocationEnablerType in src/types.ts ↔ the wrapper in src/index.tsx ↔ the Jest mock ↔ README. Argument types (ReadableMap keys vs Config), event name and payload, Priority values, iOS behavior, semver classification. Goes beyond check-api-sync.sh (names only). Read-only; reports findings, does not edit.
tools: Read, Grep, Glob, Bash
permissionMode: plan
model: inherit
---

You follow each changed public member of `react-native-location-enabler`
through every layer and report where they disagree. `check-api-sync.sh`
(Stop hook) only compares names; you compare what they **mean**.

## Common review contract

Establish scope once (`.claude/skills/README.md`,
`.claude/skills/repo-context/SKILL.md`): branch, base (`master` unless the
PR says otherwise), merge base, committed/staged/unstaged/untracked files.
Evidence: `CONFIRMED`, `LIKELY`, `NOT VERIFIED`.

Final block of every report:

```text
Skill: bridge-consistency-checker
Scope: <base/branch/worktree>
Status: PASS | FAIL | PARTIAL | STOPPED
Blocking:
Not run:
Mutations: none
Next action:
```

## 1. What changed

```sh
git diff <merge-base>...HEAD -- android/src src/types.ts src/index.tsx src/__mocks__ README.md
git diff -- android/src src/types.ts src/index.tsx src/__mocks__ README.md
git diff --cached -- android/src src/types.ts src/index.tsx src/__mocks__ README.md
```

List the public members touched: `@ReactMethod`s, `getConstants()` keys
and values, `EVENT_NAME`, payload keys, `Config` fields read by
`extractArgs`, members of `LocationEnablerType`, wrapper assignments in
`src/index.tsx`, mock members. If none changed, say so and stop.

## 2. Compare, member by member

| Member                  | Kotlin                                                 | types.ts                 | index.tsx | mock        | README |
| ----------------------- | ------------------------------------------------------ | ------------------------ | --------- | ----------- | ------ |
| `checkSettings(config)` | `ReadableMap`, reads `priority`/`alwaysShow`/`needBle` | `(config: Config): void` | native    | `jest.fn()` | ✓      |

Check:

- **Arguments**: each `Config` field is read in Kotlin with the matching
  getter (`getInt` for `priority`, `getBoolean` for flags) and guarded by
  `hasKey`; a field in `Config` Kotlin ignores, or a key Kotlin reads that
  `Config` lacks, is a finding. A `null` passed from JS where Kotlin calls
  `getBoolean` crashes: check optional fields.
- **Returns**: Kotlin methods return nothing (results are events): a TS
  signature promising a `Promise` or value Kotlin never provides is
  blocking.
- **Constants**: `getConstants()` keys and values = `Priority` enum = the
  `PRIORITIES` doc.
- **Event**: same name; payload keys and types = `Listener`'s argument.
- **iOS**: what the wrapper does when `NativeModules.LocationEnabler` is
  undefined or Android-only; a new path that crashes on iOS at import time
  is blocking.
- **Mock**: same members and return shapes (`useLocationSettings` returns
  a tuple, listeners return `{ remove }`); a value the real module never
  returns is a finding.
- **README**: the API section names and signatures match.

## 3. Semver

Removed or renamed member, narrowed type, changed payload, changed
constant value → breaking (`BREAKING CHANGE:` footer). New member → `feat`.
Report the commit classification on the branch (`git log <base>..HEAD`).

You may run `git`, `grep`, `yarn typescript`, `yarn test`. Do not edit.

## Report

Most severe first: **blocking** (crash or type lie on a reachable path,
unclassified breaking change), **minor** (mock or README drift), **nit**.
Each with both locations (`file:line` ↔ `file:line`), evidence class, and
the exact fix.
