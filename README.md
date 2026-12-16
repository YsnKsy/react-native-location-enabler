# react-native-location-enabler

[![GitHub version](https://badge.fury.io/gh/YsnKsy%2Freact-native-location-enabler.svg)](https://github.com/YsnKsy/react-native-location-enabler)
[![npm version](https://badge.fury.io/js/react-native-location-enabler.svg)](https://www.npmjs.com/package/react-native-location-enabler/)
[![Release](https://github.com/YsnKsy/react-native-location-enabler/actions/workflows/release.yaml/badge.svg?branch=master)](https://github.com/YsnKsy/react-native-location-enabler/actions/workflows/release.yaml)
[![Pull Request](https://github.com/YsnKsy/react-native-location-enabler/actions/workflows/pull-request.yaml/badge.svg)](https://github.com/YsnKsy/react-native-location-enabler/actions/workflows/pull-request.yaml)
[![GitHub issues](https://img.shields.io/github/issues/YsnKsy/react-native-location-enabler)](https://github.com/YsnKsy/react-native-location-enabler/issues)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg?style=flat-square)](https://github.com/YsnKsy/react-native-location-enabler/blob/master/CONTRIBUTING.md)

![Platform - Android](https://img.shields.io/badge/platform-Android-green.svg)
[![styled with Prettier](https://img.shields.io/badge/styled_with-Prettier-ff69b4.svg)](https://github.com/prettier/prettier)
[![semantic-release](https://img.shields.io/badge/%20%20%F0%9F%93%A6%F0%9F%9A%80-semantic--release-e10079.svg)](https://github.com/semantic-release/semantic-release)
[![GitHub license](https://img.shields.io/github/license/YsnKsy/react-native-location-enabler)](https://github.com/YsnKsy/react-native-location-enabler/blob/master/LICENSE)

This package makes it easy for a React Native app to ensure that the Android device's system settings are properly configured for the app's location needs. If your app needs to request location, the device needs to enable the appropriate system settings, such as GPS or Wi-Fi scanning. Rather than directly enabling services such as the device's GPS, your app specifies the required level of accuracy/power consumption, and the device automatically makes the appropriate changes to system settings.

<img src="example/head.png" width="100%" />

---

## Requirements

- React Native **0.73** or newer (Old and New Architecture; on the New Architecture the module runs through the interop layer). The app's Android build needs the Kotlin Gradle plugin and JDK 17, as React Native 0.73+ templates have.
- Android `minSdkVersion` **24** (React Native 0.73–0.75 templates set 21 or 23: raise it), `play-services-location` **21.0.0** or newer (21.4.0 by default), Google Play Services on the device.
- **Android only.** On iOS the module does nothing: the methods resolve `false`, listeners never fire, and the hook keeps its initial value.

## Installation

```sh
yarn add react-native-location-enabler
```

Autolinking does the rest: no Gradle change is needed. The build uses your app's Android Gradle Plugin, Kotlin and React Native versions. The library reads `compileSdkVersion`, `targetSdkVersion`, `minSdkVersion` and `playServicesLocationVersion` from `ext` of your app's `android/build.gradle`; the defaults (35, 35, 24, 21.4.0) apply only to the keys your app does not set.

---

## Usage

### Hook

```tsx
import { Button, View } from 'react-native';
import { PRIORITIES, useLocationSettings } from 'react-native-location-enabler';

const App = () => {
  const [enabled, requestResolution] = useLocationSettings(
    {
      priority: PRIORITIES.HIGH_ACCURACY, // default BALANCED_POWER_ACCURACY
      alwaysShow: true, // default false
      needBle: true, // default false
    },
    false /* optional initial status: default undefined */
  );

  return (
    <View>
      {!enabled && (
        <Button
          onPress={async () => {
            const accepted = await requestResolution();
            if (!accepted) console.log('The user declined the dialog');
          }}
          title="Request Resolution Location Settings"
        />
      )}
    </View>
  );
};
```

`enabled` is `undefined` until the first check answers. The hook checks the settings again each time the app comes back to the foreground, so it follows the user turning location off and on from the system settings.

### Promises

```ts
import {
  PRIORITIES,
  checkSettings,
  requestResolutionSettings,
} from 'react-native-location-enabler';

const config = { priority: PRIORITIES.HIGH_ACCURACY, alwaysShow: true };

async function ensureLocationSettings(): Promise<boolean> {
  if (await checkSettings(config)) return true;
  // Shows Play Services' dialog; resolves with the user's choice.
  return requestResolutionSettings(config);
}
```

### Listener

Each check and each dialog also emits `onChangeLocationSettings`:

```ts
import { addListener, checkSettings } from 'react-native-location-enabler';

const subscription = addListener(({ locationEnabled }) =>
  console.log(`Location is ${locationEnabled ? 'enabled' : 'disabled'}`)
);

checkSettings({});

// ...
subscription.remove();
```

The default export (`import LocationEnabler from 'react-native-location-enabler'`) has the same members as the named exports. With CommonJS `require` (the package ships CommonJS and ES module builds), use `require('react-native-location-enabler').default` or the named exports.

### Example app

```sh
git clone https://github.com/YsnKsy/react-native-location-enabler.git && cd react-native-location-enabler
yarn bootstrap        # installs the library and the example
yarn example start    # Metro
yarn example android  # builds and installs the example on a device or emulator
```

<p align="center">
  <img src="example/step-1.png" width="30%" style="margin: 5px;" /><img src="example/step-2.png" width="30%" style="margin: 5px;" /><img src="example/step-3.png" width="30%" style="margin: 5px;" />
</p>

---

## API

### `PRIORITIES`

```ts
import { PRIORITIES } from 'react-native-location-enabler';

const { HIGH_ACCURACY, BALANCED_POWER_ACCURACY, LOW_POWER, NO_POWER } =
  PRIORITIES;
```

Quality of service of the location request the settings are checked against; the values are Play Services' priorities (100, 102, 104, 105). `HIGH_ACCURACY` asks for the most accurate locations (GPS); `NO_POWER` for no additional power consumption. The `Priority` enum has the same values.

### `Config`

| Key          | Type       | Default                   | Description                                                                                                |
| ------------ | ---------- | ------------------------- | ---------------------------------------------------------------------------------------------------------- |
| `priority`   | `Priority` | `BALANCED_POWER_ACCURACY` | Accuracy the app needs.                                                                                    |
| `alwaysShow` | `boolean`  | `false`                   | Location is required to continue: changes the wording and appearance of the dialog.                        |
| `needBle`    | `boolean`  | `false`                   | The app needs BLE scanning: the dialog asks to turn on BLE scan mode, or Bluetooth when it is unsupported. |

### `useLocationSettings(config, initial?): [enabled, requestResolution]`

- `enabled: boolean | undefined`: whether the settings satisfy `config`; `undefined` (or `initial`) until known.
- `requestResolution(): Promise<boolean>`: shows the dialog, resolves with the result and updates `enabled` (unless `config` changed meanwhile: the new config's check sets it).

### `checkSettings(config): Promise<boolean>`

Resolves whether the device's settings satisfy `config`; `false` when the app has no current activity or `config` is invalid (a value of the wrong type, a priority that is not one of `PRIORITIES`). Also emits `onChangeLocationSettings`.

### `requestResolutionSettings(config): Promise<boolean>`

Shows Play Services' dialog to turn on the settings `config` needs. Resolves `true` at once when they are already on, otherwise with the user's choice; `false` when there is no current activity, the dialog is declined or cannot be shown, its activity goes away before answering, or `config` is invalid. A call made while the dialog is shown does not open a second one: once the dialog closes, it resolves with whether its own `config` is then satisfied. Also emits `onChangeLocationSettings`.

### `addListener(listener, context?): { remove() }`

Calls `listener({ locationEnabled })` each time `onChangeLocationSettings` is emitted, until `remove()`.

### `once(listener, context?): { remove() }`

Like `addListener`, removed after the first event.

### Types

`Config`, `Priority` (enum, same values as `PRIORITIES`), `Priorities`, `Listener`, `Subscription` (`{ remove() }`), `LocationStatus` (`boolean | undefined`), `LocationSettings` (the hook's tuple) and `LocationEnablerType` (the shape of the default export) are exported for TypeScript.

---

## Migrating from 4.x to 5.0

- React Native 0.73+, `minSdkVersion` 24 and `play-services-location` 21+ are required. Remove any `kotlinVersion`, `gradelVersion` or `kotlinCoroutinesVersion` you set for this library: it now uses your app's versions.
- The config is read on each call: a key you leave out takes its default (`BALANCED_POWER_ACCURACY`, `false`, `false`), not the value of an earlier call (4.x kept the last values it received).
- `checkSettings` and `requestResolutionSettings` return a `Promise<boolean>`; the event is still emitted. `requestResolution` from the hook returns that promise too.
- `requestResolutionSettings` now always answers: `true` when the settings are already on, `false` when they cannot be resolved (4.x emitted nothing in these cases).
- The hook no longer stops updating once location is enabled: it checks again when its config changes and each time the app returns to the foreground. An `initial` value of `false` is kept (4.x turned it into `undefined`).
- On iOS, importing the package no longer crashes and `addListener` / `once` return an object with `remove()`.
- Named exports are available next to the default export. The default export is no longer `NativeModules.LocationEnabler`: `getConstants()` and other native members are not on it (use `PRIORITIES`).
- `addListener` / `once` return `{ remove() }` (`Subscription`) instead of `EmitterSubscription` on Android too: code typed against `EmitterSubscription` (`emitter`, `listener`) must use `remove()` only. `LocationSettings`' second element is `() => Promise<boolean>`.
- The package ships CommonJS and ESM builds behind an `exports` map: deep imports into the package's `lib` or `src` folders are no longer supported.
- The hook no longer updates from `onChangeLocationSettings` emitted by other callers; subscribe with `addListener` for that.

---

## Contributing

Press the **_`STAR`_** button 😀 and see the [contributing guide](CONTRIBUTING.md) to learn how to contribute to the repository and the development workflow.

## Code of Conduct

See the [code of conduct guide](CODE_OF_CONDUCT.md).

## License

See the [MIT License](LICENSE)
