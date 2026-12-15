---
name: verify-android
description: Compile the Kotlin module through the example app and, when a device or emulator with Google Play Services is attached, install the example and walk the manual checklist (location off → event false, resolution dialog accept/cancel, BLE, app backgrounded during the dialog, logcat clean). Reports what passed, failed or could not run.
disable-model-invocation: true
argument-hint: '[compile|device|all] (default: all when android/ changed)'
---

# Verify the Android module

CI does not build Android: this skill is the only check of the Kotlin
code. Never commit, push or edit source files here; it builds, runs and
reports. Use a timeout on every Gradle command; never poll in a tight
loop.

## 1. Preconditions

- `example/node_modules` exists (else ask to run `yarn bootstrap`).
- A JDK the example's Gradle wrapper accepts (`java -version`; read
  `example/android/gradle/wrapper/gradle-wrapper.properties`). An old
  Gradle wrapper fails on a recent JDK: say which JDK is needed rather
  than changing the wrapper here.
- Device step: `adb devices` shows one device in `device` state, with
  Google Play Services (an emulator image "Google APIs" or "Google Play").
  If none, list AVDs (`emulator -list-avds`) and ask before booting one.

## 2. Compile

```sh
cd example/android && ./gradlew :react-native-location-enabler:compileDebugKotlin --console=plain
```

Report Kotlin warnings introduced by the branch (compare with
`git stash`-free reasoning: list warnings on changed lines only).

## 3. Install and run (device step)

```sh
yarn example start      # Metro, in the background (run_in_background); stop it at the end by its task id
yarn example android    # builds and installs the debug app
adb logcat -c && adb logcat -s ReactNativeJS:V LocationEnabler:V AndroidRuntime:E > "<scratchpad>/logcat.txt"   # background
```

Then, with the user driving the device (Claude cannot tap a system
dialog reliably; ask the user to do each step and report what they see,
or use `adb shell` only for settings toggles):

| #   | Step                                                                                                                       | Expected                                                                      |
| --- | -------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------- |
| 1   | Location off (`adb shell settings put secure location_mode 0` on older APIs, or the quick settings tile), open the example | status shows off (`locationEnabled: false` event)                             |
| 2   | Tap the enable button → system dialog → **OK**                                                                             | location turns on, status on (`true`)                                         |
| 3   | Turn off again, enable → **No thanks**                                                                                     | status stays off (`false`), no crash                                          |
| 4   | `needBle: true` with Bluetooth off (if the example exposes it)                                                             | dialog mentions BLE scanning / Bluetooth                                      |
| 5   | Open the dialog, press Home, come back                                                                                     | no crash; a result or a documented no-result                                  |
| 6   | Rotate during the dialog                                                                                                   | no crash                                                                      |
| 7   | logcat                                                                                                                     | no `AndroidRuntime` FATAL, no exception from `com.reactnativelocationenabler` |

Run only the rows the branch's change can affect, plus 1–3 as smoke
tests. A row not run is listed as **manual / not run**, never as passed.

## 4. On failure

Read the first real error: Gradle's first `e:` / `FAILURE:` block;
logcat's first `FATAL EXCEPTION` with its stack. Classify: code (the
branch), build setup (JDK, Gradle, autolinking, Metro cache: `yarn example
start --reset-cache`), environment (no Play Services, emulator image).
Suggest the fix; do not apply code changes.

## 5. Report

```
verify-android <branch>: PASS | FAIL | PARTIAL
compile:   ✓ | ✗ <first error> | – not run (no JDK)
device:    <model / API level / Play Services version> | – none attached
checklist: 1 ✓ 2 ✓ 3 ✗ (…) 4 – 5 ✓ 6 – 7 ✓
```

Stop Metro and logcat (the background tasks you started) before
reporting.

Follow `.claude/skills/README.md` for shared scope, mutation, and report requirements.
