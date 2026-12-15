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
yarn test                              # Jest (preset react-native)
yarn test src/__tests__/index.test.tsx # one file;  add -t '<name>' for one test
yarn typescript                        # tsc --noEmit
yarn lint                              # ESLint + Prettier (yarn lint --fix)
yarn format                            # Prettier over js/json/md/ts (CI runs it)
yarn prepare                           # bob build → lib/ (commonjs, module, typescript)
yarn claude:check                      # .claude/ agents, skills, hooks and routing table

yarn example start                     # Metro for the example app
yarn example android                   # build + install the example on a device/emulator
cd example/android && ./gradlew :react-native-location-enabler:compileDebugKotlin   # compile the Kotlin module
```

The Kotlin module has no standalone Gradle build: it compiles through the
example app (`example/android`), which needs `yarn bootstrap` first and a
JDK the example's Gradle wrapper accepts. CI
(`.github/workflows/pull-request.yaml`) runs `yarn format`, `yarn lint`,
`yarn test`, `yarn prepare`; it does not build Android. `yarn release`
(semantic-release) runs only in `.github/workflows/release.yaml`.

## Architecture

```
src/index.tsx      NativeModules.LocationEnabler + NativeEventEmitter; adds addListener, once,
                   PRIORITIES and the useLocationSettings hook on top of the native object
src/types.ts       public types: Priority, Config, Listener, LocationEnablerType (the API contract)
src/__mocks__/react-native-location-enabler.ts   Jest mock, same shape as the API
android/src/main/java/com/reactnativelocationenabler/
  LocationEnablerModule.kt    @ReactMethod checkSettings / requestResolutionSettings,
                              getConstants() (PRIORITIES), event onChangeLocationSettings
  LocationEnablerPackage.kt   ReactPackage registration
example/           demo app (RN 0.63, Java MainApplication) using the library from source
```

- **One contract, three places.** A public member is declared in
  `LocationEnablerType` (`src/types.ts`), implemented in Kotlin
  (`@ReactMethod`, or a key of `getConstants()`) or in `src/index.tsx`,
  and present in the mock. The event name `onChangeLocationSettings` and
  its payload `{ locationEnabled: boolean }` are written in both Kotlin and
  TS: change both. `Priority` values must equal Play Services'
  `PRIORITY_*` constants (100, 102, 104, 105).
- **Native results come back as events, not promises.** `checkSettings`
  and `requestResolutionSettings` return nothing; the result is emitted
  through `RCTDeviceEventEmitter`, and the dialog's result arrives in
  `onActivityResult` (request code 29).
- **Kotlin rules**: `currentActivity` can become null at any time (check
  it once into a local, no `!!`); Play Services callbacks run on the main
  thread; never block the JS or UI thread; log with `android.util.Log` and
  the module tag, not `println`; the activity listener registered in
  `init` lives as long as the module.
- **Managed files, never edited by hand**: `lib/` (bob build),
  `yarn.lock`, `example/yarn.lock`, `example/android/app/debug.keystore`.

## Adding or changing a public method

Kotlin → types → wrapper → mock → tests → docs, one commit per layer
(skill `/add-native-method`):

1. `LocationEnablerModule.kt`: the `@ReactMethod` (or a constant in
   `getConstants()`), reusing `extractArgs` and the settings request
   builder. Compile it from `example/android`.
2. `src/types.ts`: the signature in `LocationEnablerType`, with TSDoc.
3. `src/index.tsx` when the method needs JS logic (hook, listener,
   platform guard: Android-only behavior stays a no-op on iOS).
4. `src/__mocks__/react-native-location-enabler.ts`: the same member and
   return shape (`jest.fn()`; subscriptions return `{ remove }`).
5. A test in `src/__tests__/`.
6. `README.md` (API section and example).

## Testing model

- `src/__tests__/` runs over the mock (`jest.mock('react-native-location-enabler')`):
  it checks the API shape, not native behavior.
- Native behavior is checked on the example app (device or emulator with
  Google Play Services): location off, dialog, accept / cancel, BLE, app
  backgrounded during the dialog. The `/verify-android` skill runs it.

## Known pitfalls

- The stack is old (RN 0.63, Gradle with `jcenter()`, Node 12/14 in CI,
  `@types/react-native` 0.62): bumping one piece often forces the example
  and the Gradle setup to move with it.
- `src/__mocks__/` is excluded from the published package
  (`"!**/__mocks__"` in `package.json` `files`): it serves this
  repository's tests only.
- `.prettierignore` skips `android/`, `ios/` and `package.json`.

## Conventions

- Commits: Conventional Commits (commitlint), scopes `android`, `js`,
  `example`, `ci`, `claude`, `docs`: one layer per commit (types, wrapper
  and mock are the same `js` layer).
- semantic-release on `master` picks the version: `feat` → minor,
  `fix`/`perf` → patch, `BREAKING CHANGE:` → major. A changed signature,
  event payload or constant value, or a removed method, is breaking.
