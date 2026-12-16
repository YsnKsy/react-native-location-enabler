# AGENTS.md

Instructions for coding agents working in this repository. Human
contributors: [CONTRIBUTING.md](CONTRIBUTING.md). Claude Code reads
[CLAUDE.md](CLAUDE.md), which imports this file.

## What this is

`react-native-location-enabler`: a React Native native module, **Android
only**, that checks whether the device's location settings (GPS, Wi-Fi
scanning, BLE) match what the app needs and shows Google Play Services'
resolution dialog to turn them on. Three layers: a Kotlin module
(`android/`), a TypeScript wrapper with a React hook (`src/`), and a Jest
mock used by the repository's tests (`src/__mocks__/`). On iOS the module
does nothing (`addListener` returns a no-op). Yarn 1 (classic), base
branch `master`.

## Commands

```sh
yarn bootstrap                         # install root + example (Yarn 1; CI uses --frozen-lockfile)
yarn test                              # Jest (preset @react-native/jest-preset)
yarn test src/__tests__/wrapper.test.tsx # one file;  add -t '<name>' for one test
yarn typescript                        # tsc --noEmit
yarn lint                              # ESLint 9 flat config + Prettier (yarn lint --fix)
yarn format                            # Prettier --write; CI runs yarn format:check
yarn bob build                         # lib/ (commonjs + module ESM, typescript); `yarn prepare` also installs husky
yarn claude:check                      # .claude/ agents, skills, hooks and routing table

yarn example start                     # Metro for the example app
yarn example android                   # build + install the example on a device/emulator
cd example/android && ./gradlew :react-native-location-enabler:compileDebugKotlin   # compile the Kotlin module
```

The Kotlin module has no standalone Gradle build: it compiles through the
example app (`example/android`), which needs `yarn bootstrap` first and a
JDK 17–21 (Gradle 9). CI (`.github/workflows/pull-request.yaml`) runs
`yarn format:check`, `yarn lint`, `yarn typescript`, `yarn test`,
`yarn bob build` on Node 22/24, and compiles the Kotlin module through the
example (JDK 17). semantic-release runs only in
`.github/workflows/release.yaml`, called directly rather than through
`yarn release` (see Known pitfalls).

## Architecture

```
src/index.tsx      own exported object (never mutates NativeModules): checkSettings /
                   requestResolutionSettings (Promise), addListener, once, PRIORITIES (JS
                   constants), useLocationSettings; named exports + default; no-op on iOS
src/types.ts       public types: Priority, Config, Listener, LocationEnablerType (the API contract)
src/__mocks__/react-native-location-enabler.ts   Jest mock, same shape as the API
android/src/main/java/com/reactnativelocationenabler/
  LocationEnablerModule.kt    @ReactMethod checkSettings / requestResolutionSettings,
                              getConstants() (PRIORITIES), event onChangeLocationSettings
  LocationEnablerPackage.kt   ReactPackage registration
example/           demo app (RN 0.89, Kotlin, New Architecture; Android only) using the
                   library from source (react-native.config.js, react-native-monorepo-config)
```

- **One contract, three places.** A public member is declared in
  `LocationEnablerType` (`src/types.ts`), implemented in Kotlin
  (`@ReactMethod`, or a key of `getConstants()`) or in `src/index.tsx`,
  and present in the mock. The event name `onChangeLocationSettings` and
  its payload `{ locationEnabled: boolean }` are written in both Kotlin and
  TS: change both. `Priority` values must equal Play Services'
  `PRIORITY_*` constants (100, 102, 104, 105).
- **Results come back as a promise and as an event.** `checkSettings`
  and `requestResolutionSettings` take a `Promise` and call `settle()`,
  which resolves it and emits the same value through
  `RCTDeviceEventEmitter`. The dialog's result arrives in
  `onActivityResult` (request code 29) for every promise in
  `pendingResolutions` (one dialog at a time; later callers wait for it);
  every path settles (already on → `true`, not resolvable → `false`).
- **Legacy bridge module**: `@ReactMethod`s plus empty `addListener` /
  `removeListeners` (needed by `NativeEventEmitter`); on the New
  Architecture it runs through the interop layer.
- **Kotlin rules**: `reactApplicationContext.currentActivity` can become
  null at any time (check it once into a local, no `!!`); the config is read
  per call (no shared state); Play Services callbacks run on the main
  thread; never block the JS or UI thread; log with `android.util.Log` and
  the module tag, not `println`; the activity listener registered in
  `init` lives as long as the module.
- **Managed files, never edited by hand**: `lib/` (bob build),
  `yarn.lock`, `example/yarn.lock`, `example/android/app/debug.keystore`.

## Adding or changing a public method

Kotlin → types → wrapper → mock → tests → docs, one commit per layer
(skill `/add-native-method`):

1. `LocationEnablerModule.kt`: the `@ReactMethod` (or a constant in
   `getConstants()`), reusing `buildSettingsRequest` and `settle`. Compile
   it from `example/android`.
2. `src/types.ts`: the signature in `LocationEnablerType`, with TSDoc.
3. `src/index.tsx` when the method needs JS logic (hook, listener,
   platform guard: Android-only behavior stays a no-op on iOS).
4. `src/__mocks__/react-native-location-enabler.ts`: the same member and
   return shape (`jest.fn()`; subscriptions return `{ remove }`).
5. A test in `src/__tests__/`.
6. `README.md` (API section and example).

## Testing model

- `src/__tests__/index.test.tsx` runs over the mock
  (`jest.mock('react-native-location-enabler')`): it checks the API shape
  apps' tests rely on. `src/__tests__/wrapper.test.tsx` runs the real
  `src/index.tsx` over a fake `react-native` (`jest.isolateModules`):
  iOS no-op, promises, events, the hook and `AppState`.
- Native behavior is checked on the example app (device or emulator with
  Google Play Services): location off, dialog, accept / cancel, BLE, app
  backgrounded during the dialog. The `/verify-android` skill runs it.

## Known pitfalls

- `android/build.gradle` has no `buildscript`: AGP, Kotlin and
  `react-android` come from the host app. Bumping React Native means
  regenerating the example from `create-react-native-library` (vanilla
  example) rather than editing its Gradle files by hand.
- Yarn 1 without workspaces (a workspace root must be `private`, which
  would block publishing): root and example keep separate lockfiles, and
  `example/metro.config.js` passes `workspaces: []` to
  `react-native-monorepo-config` (it finds the library by the root's name).
- TypeScript 6 includes no `@types` by default: `tsconfig.json` lists
  `types: ["jest", "node"]`.
- `src/__mocks__/` is excluded from the published package
  (`"!**/__mocks__"` in `package.json` `files`): it serves this
  repository's tests only.
- `.prettierignore` skips `android/`, `ios/` and `package.json`.
- semantic-release masks as `[secure]` the value of every environment
  variable whose name contains `key`, `auth`, `token`, `secret`…; run
  through Yarn, that includes `npm_package_keywords_*` and
  `npm_package_author_*`, which masked "android", "location" and the
  author URL in the 5.0.0 notes. Hence the workflow runs
  `./node_modules/.bin/semantic-release`, not `yarn release`.
- The release commit and its tag are pushed before `npm publish`: if the
  publish fails, the tag exists and the next run will not publish that
  version again. Publish it by hand from the tag (`/release`, recovery).

## Conventions

- Commits: Conventional Commits (commitlint), scopes `android`, `js`,
  `example`, `ci`, `claude`, `docs`: one layer per commit (types, wrapper
  and mock are the same `js` layer).
- semantic-release on `master` picks the version: `feat` → minor,
  `fix`/`perf` → patch, `BREAKING CHANGE:` → major. A changed signature,
  event payload or constant value, or a removed method, is breaking.
