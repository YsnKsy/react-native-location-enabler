---
name: bump-deps
description: Update JavaScript or Android/Gradle dependencies of react-native-location-enabler safely: through yarn (lockfiles never edited by hand), respecting the version couplings (react-native ↔ react ↔ @types ↔ Jest preset; Kotlin ↔ AGP ↔ Gradle ↔ JDK; Play Services location), with the full check suite, the Kotlin compile and a supply-chain review by dependency-reviewer.
disable-model-invocation: true
argument-hint: "[js|android|all|<package>[@version]] (default: all, compatible updates only)"
---

# Bump dependencies

Target: `${ARGUMENTS:-all}`. Never commit, push or open a PR unless the
user asks; this skill updates, checks and reports. One group per change
(JS dev tooling, release tooling, React Native + example, Android Gradle
defaults) so a regression is easy to bisect and revert.

## 0. Start clean

```sh
git status --short   # must be clean; document and stop for unrelated changes
```

On `master`, ask before creating a branch (`chore/deps-<what>`).

## 1. Couplings

| Group            | Must move together                                                                                                                                                                                                                                   | Why                                                                                                                                                    |
| ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| React Native     | `react-native`, `react`, `@types/react-native`, `@types/react`, `@react-native-community/eslint-config`, Jest preset (`preset: react-native`), `example/package.json` (`react-native`, `react`, Metro, Babel preset), `example/android` Gradle setup | RN pins React exactly; the example must run the same RN as the dev dependency; a new RN major changes the Android template (Gradle, AGP, Java version) |
| Peers            | `peerDependencies` (`react`, `react-native`: `*` today)                                                                                                                                                                                              | narrowing a peer range is breaking                                                                                                                     |
| Lint/format      | `eslint`, `eslint-config-prettier`, `eslint-plugin-prettier`, `prettier`                                                                                                                                                                             | Prettier 2→3 and ESLint 7→9 change formats and config files                                                                                            |
| Test             | `jest`, `@types/jest`, `babel-jest` via the RN preset                                                                                                                                                                                                | Jest majors change environments and config                                                                                                             |
| Build            | `react-native-builder-bob`, `typescript`                                                                                                                                                                                                             | bob output in `lib/` and the `typescript` target                                                                                                       |
| Release          | `semantic-release`, `@semantic-release/*`, `commitlint`, `@commitlint/config-conventional`, `husky`, `commitizen`                                                                                                                                    | plugins track the semantic-release major; husky ≥ 6 ignores the `husky.hooks` block of `package.json` (migrate it to `.husky/`)                        |
| Android defaults | `android/gradle.properties` (`kotlinVersion`, `kotlinCoroutinesVersion`, `playServicesLocationVersion`, `compileSdkVersion`, `targetSdkVersion`, `minSdkVersion`, `gradelVersion`) ↔ `example/android` (AGP, Gradle wrapper, Kotlin) ↔ JDK           | Kotlin needs a matching AGP; AGP needs a Gradle range and a JDK; host apps inherit these defaults                                                      |

## 2. Update through the tools

Hooks refuse hand edits of `yarn.lock` and `example/yarn.lock`.

```sh
yarn outdated                         # what is behind (read-only)
yarn upgrade <pkg>@<version>          # one root package (Yarn 1)
yarn example upgrade <pkg>@<version>  # one example package
```

`yarn upgrade-interactive` is interactive: ask the user to run
`! yarn upgrade-interactive --latest`. Android versions are plain edits of
`android/gradle.properties` / `example/android/*.gradle` /
`gradle-wrapper.properties` (prefer `./gradlew wrapper --gradle-version <v>`
from `example/android` for the wrapper).

## 3. Check everything

Collect every result, do not stop at the first failure:

```sh
yarn bootstrap
yarn format && git diff --stat     # report formatting drift from a new Prettier
yarn lint && yarn typescript && yarn test --ci && yarn prepare
cd example/android && ./gradlew :react-native-location-enabler:compileDebugKotlin --console=plain
```

React Native, Play Services or Kotlin moved: also `/verify-android` on a
device or emulator.

## 4. Supply-chain review

Run `dependency-reviewer` on the branch. A non-registry source, a changed
integrity for the same version, a new install script, or a new shipped
dependency without justification means the bump is not ready.

## 5. Commit

- Raised `minSdkVersion`, narrowed peers, a changed default that breaks
  host builds → `feat`/`fix` with `BREAKING CHANGE:`.
- Android defaults that host apps inherit → `fix(android): …` (patch).
- Dev-only or lockfile-only → `chore(deps): bump <what> <old> → <new>`.

## Report

```
Bump <target>: READY | NOT READY
Moved:      JS: <pkg> a → b (dev|peer), …  Android: kotlin a → b, …
Couplings:  RN/React/@types ✓ | Kotlin/AGP/Gradle/JDK ✓
Checks:     ✓ lint ✓ typescript ✓ test ✓ prepare ✓ kotlin compile – device (not run: …)
Review:     dependency-reviewer: 0 blocking, 1 to check
```

Follow `.claude/skills/README.md` for shared scope, mutation, and report requirements.
