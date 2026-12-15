import LocationEnabler, {
  PRIORITIES,
  checkSettings,
} from 'react-native-location-enabler';

jest.mock('react-native-location-enabler');

// The mock is what apps' tests use: it must keep the shape of the public API.
describe('react-native-location-enabler mock', () => {
  const options = { priority: 100, alwaysShow: false, needBle: false };

  test('useLocationSettings returns [status, requestResolution]', async () => {
    const [enabled, requestResolution] =
      LocationEnabler.useLocationSettings(options);
    expect(enabled).toBeUndefined();
    await expect(requestResolution()).resolves.toBe(true);
  });

  test('addListener and once return a subscription', () => {
    expect(typeof LocationEnabler.addListener(() => {}).remove).toBe(
      'function'
    );
    expect(typeof LocationEnabler.once(() => {}).remove).toBe('function');
  });

  test('checkSettings and requestResolutionSettings return promises', async () => {
    await expect(LocationEnabler.checkSettings(options)).resolves.toBe(true);
    await expect(
      LocationEnabler.requestResolutionSettings(options)
    ).resolves.toBe(true);
  });

  test('named exports match the default export', () => {
    expect(checkSettings).toBe(LocationEnabler.checkSettings);
    expect(PRIORITIES).toBe(LocationEnabler.PRIORITIES);
  });

  test('PRIORITIES', () => {
    expect(LocationEnabler.PRIORITIES).toEqual({
      HIGH_ACCURACY: 100,
      BALANCED_POWER_ACCURACY: 102,
      LOW_POWER: 104,
      NO_POWER: 105,
    });
  });
});
