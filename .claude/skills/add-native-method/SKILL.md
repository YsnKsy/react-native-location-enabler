---
name: add-native-method
description: Add or change a public method, constant or event of react-native-location-enabler across every layer, in order: Kotlin @ReactMethod → src/types.ts → src/index.tsx → Jest mock → test → README, one commit per layer, with the compile, checks and reviewers each layer needs. Use for any change to the public API.
argument-hint: "<what to add or change, e.g. 'isLocationEnabled(): Promise<boolean>'>"
---

# Add or change a public method

Goal: `$ARGUMENTS`. The contract is described in AGENTS.md ("One contract,
three places"). The `check-api-sync.sh` hook flags a name missing from a
layer at the end of each turn; this skill keeps the meaning aligned too.

## 0. Design first

Before editing, write down (and confirm with the user when it is a public
API decision):

- the TypeScript signature and TSDoc;
- result delivery: an event (current style) or a `Promise` (Kotlin
  `Promise` parameter, `resolve`/`reject` with stable error codes): a
  promise is simpler for callers; an event fits repeated or delayed
  results (activity results);
- iOS behavior (Android-only module): no-op, a constant value, or a
  rejected promise with a documented code;
- semver: new member → `feat`; a changed signature, payload or constant →
  `BREAKING CHANGE:`.

## 1. Kotlin (`kotlin-android-expert`)

`android/src/main/java/com/reactnativelocationenabler/LocationEnablerModule.kt`:
the `@ReactMethod` (or a `getConstants()` key), reusing `extractArgs` and
the settings request builder; null-safe `currentActivity`; no blocking on
the calling thread; one result per call on every path. Compile:

```sh
cd example/android && ./gradlew :react-native-location-enabler:compileDebugKotlin --console=plain
```

Commit: `feat(android): …`.

## 2. TypeScript (`react-native-expert`)

- `src/types.ts`: the member in `LocationEnablerType`, with TSDoc; new
  option keys in `Config`; new payload types next to `Listener`.
- `src/index.tsx`: only if JS logic is needed (hook, listener, iOS guard).
- `src/__mocks__/react-native-location-enabler.ts`: the same member with
  the same return shape.
- `src/__tests__/`: a test (mock shape at least; a wrapper test with a
  mocked `NativeModules` when `src/index.tsx` changed).

```sh
yarn typescript && yarn lint && yarn test --ci
```

Commit: `feat(js): …`.

## 3. Docs

`README.md`: API section (signature, options, result, iOS behavior) and
the usage example. Commit: `docs: …` (or with the js commit).

## 4. Validate

- `/verify-android` for the new behavior on a device.
- Reviewers from the routing table (`/pre-pr`): at least
  `native-module-reviewer`, `bridge-consistency-checker`,
  `docs-sync-reviewer`.

## Report

```
add-native-method <name>: DONE | PARTIAL
Layers:  android ✓  types ✓  wrapper ✓|n/a  mock ✓  test ✓  README ✓
Checks:  ✓ kotlin compile ✓ typescript ✓ lint ✓ test – device (not run: …)
Commits: <sha> feat(android) …, <sha> feat(js) …
```

Follow `.claude/skills/README.md` for shared scope, mutation, and report requirements.
