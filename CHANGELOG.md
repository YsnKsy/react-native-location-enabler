# [5.0.0](https://github.com/YsnKsy/react-native-location-enabler/compare/v4.1.1...v5.0.0) (2026-12-16)

* feat(android)!: modern Gradle setup, promise results and native fixes ([8b0a867](https://github.com/YsnKsy/react-native-location-enabler/commit/8b0a867103ac1e90c0123193893432940291f29f)), closes [#197](https://github.com/YsnKsy/react-native-location-enabler/issues/197) [#212](https://github.com/YsnKsy/react-native-location-enabler/issues/212) [#215](https://github.com/YsnKsy/react-native-location-enabler/issues/215) [#204](https://github.com/YsnKsy/react-native-location-enabler/issues/204) [#211](https://github.com/YsnKsy/react-native-location-enabler/issues/211) [#216](https://github.com/YsnKsy/react-native-location-enabler/issues/216) [#210](https://github.com/YsnKsy/react-native-location-enabler/issues/210)
* feat(js)!: promise API, iOS-safe wrapper, hook fixes and toolchain update ([4f6db8e](https://github.com/YsnKsy/react-native-location-enabler/commit/4f6db8efc6f0503085a964eb05542fd19491400f)), closes [#216](https://github.com/YsnKsy/react-native-location-enabler/issues/216) [#191](https://github.com/YsnKsy/react-native-location-enabler/issues/191) [#214](https://github.com/YsnKsy/react-native-location-enabler/issues/214)
* feat(js)!: promise API, iOS-safe wrapper, hook fixes and toolchain update ([f87a56d](https://github.com/YsnKsy/react-native-location-enabler/commit/f87a56d868dc9bd1a9d0765a6757ff8c2b249c06)), closes [#216](https://github.com/YsnKsy/react-native-location-enabler/issues/216) [#191](https://github.com/YsnKsy/react-native-location-enabler/issues/191) [#214](https://github.com/YsnKsy/react-native-location-enabler/issues/214)

### Bug Fixes

* **android:** default play-services-location to 21.4.0 ([8117da0](https://github.com/YsnKsy/react-native-location-enabler/commit/8117da0551ae6098d08e157e4da178d2f3b8574e))
* **android:** emit no event when nothing is settled, keep a recreated activity's dialog ([2b40f97](https://github.com/YsnKsy/react-native-location-enabler/commit/2b40f97f6b92cdbc2031d3528bafc8e8b0cd9c6c))
* **android:** never leave a resolution waiting on a lost dialog ([55e4dcd](https://github.com/YsnKsy/react-native-location-enabler/commit/55e4dcdf1479c5bb33e315972bdc023cf99fb31e))
* **android:** one resolution dialog at a time and safer settings parsing ([c260625](https://github.com/YsnKsy/react-native-location-enabler/commit/c2606255c06e8f21737a6c839ef157902585f05e))
* **android:** one resolution dialog at a time and safer settings parsing ([00adad7](https://github.com/YsnKsy/react-native-location-enabler/commit/00adad7fb79ec03d6c5c07df04326b232257643a))
* **android:** re-check waiting callers with the activity receiving the result ([2d098be](https://github.com/YsnKsy/react-native-location-enabler/commit/2d098be0b8ea484859ba1324ad586a36d83be777))
* **example:** run Metro without a workspace root ([bcbd48d](https://github.com/YsnKsy/react-native-location-enabler/commit/bcbd48d24af6f38a7c8fb776fc6dc8de638980d9))
* **example:** run Metro without a workspace root ([be4d92f](https://github.com/YsnKsy/react-native-location-enabler/commit/be4d92faeea0e90d55ed17cac665af9709c85af4))
* **js:** drop a hook result for a superseded config and document the native answers ([11b016c](https://github.com/YsnKsy/react-native-location-enabler/commit/11b016c0dba386819f71c16dd45e95bacb5b7ea7))
* **js:** ship a CommonJS build and require React Native 0.73 ([4ec40a5](https://github.com/YsnKsy/react-native-location-enabler/commit/4ec40a5ed95befe9e6d08d8f40c11d304ec0aa22))
* **js:** ship a CommonJS build and require React Native 0.73 ([a7f49bd](https://github.com/YsnKsy/react-native-location-enabler/commit/a7f49bd9a064f180d0b0111d1bb97a61a9241570))

### BREAKING CHANGES

* checkSettings and requestResolutionSettings return a
Promise<boolean>, and so does the hook's requestResolution (the second
element of LocationSettings); the hook no longer stops checking once
location is enabled and no longer follows events emitted by other
callers; the default export is no longer NativeModules.LocationEnabler
(getConstants and other native members are gone: use PRIORITIES);
addListener / once return { remove } instead of EmitterSubscription;
the package ships CommonJS and ESM builds behind an exports map, so
deep imports into its lib and src folders are no longer supported.

* requires React Native >= 0.73 and minSdkVersion 24; the
kotlinVersion, gradelVersion and kotlinCoroutinesVersion overrides are gone.

