// Tests of the real wrapper (src/index.tsx) over a fake native module.
import * as React from 'react';
import { DeviceEventEmitter, NativeEventEmitter } from 'react-native';
import { act, renderHook, waitFor } from '@testing-library/react-native';

type Native = {
  checkSettings: jest.Mock;
  requestResolutionSettings: jest.Mock;
  addListener: jest.Mock;
  removeListeners: jest.Mock;
};

const EVENT = 'onChangeLocationSettings';

function fakeNative(enabled = true): Native {
  return {
    checkSettings: jest.fn(() => Promise.resolve(enabled)),
    requestResolutionSettings: jest.fn(() => Promise.resolve(enabled)),
    addListener: jest.fn(),
    removeListeners: jest.fn(),
  };
}

// Evaluates src/index.tsx again for `os` and `native`. React is shared with
// the renderer; react-native is a small fake around the real NativeEventEmitter,
// so the events emitted on DeviceEventEmitter reach the wrapper.
function load(os: 'android' | 'ios', native?: Native) {
  let appStateHandler: ((state: string) => void) | undefined;
  const appStateRemove = jest.fn();
  const fakeReactNative = {
    Platform: { OS: os },
    NativeModules: { LocationEnabler: native },
    NativeEventEmitter,
    AppState: {
      addEventListener: (_type: string, handler: (state: string) => void) => {
        appStateHandler = handler;
        return { remove: appStateRemove };
      },
    },
  };
  let lib!: typeof import('../index');
  jest.isolateModules(() => {
    jest.doMock('react', () => React);
    jest.doMock('react-native', () => fakeReactNative);
    lib = require('../index');
  });
  return {
    lib,
    emit: (value: boolean) =>
      DeviceEventEmitter.emit(EVENT, { locationEnabled: value }),
    appState: (state: string) => appStateHandler?.(state),
    appStateRemove,
  };
}

describe('on iOS', () => {
  test('importing does not throw and every call is a no-op', async () => {
    const { lib } = load('ios');
    await expect(lib.checkSettings({})).resolves.toBe(false);
    await expect(lib.requestResolutionSettings({})).resolves.toBe(false);
    expect(() => lib.addListener(jest.fn()).remove()).not.toThrow();
    expect(() => lib.once(jest.fn()).remove()).not.toThrow();
    expect(lib.PRIORITIES.HIGH_ACCURACY).toBe(100);
  });

  test('the hook keeps its initial status and unmounts cleanly', async () => {
    const { lib } = load('ios');
    const { result, unmount } = await renderHook(() =>
      lib.useLocationSettings({}, false)
    );
    expect(result.current[0]).toBe(false);
    await expect(unmount()).resolves.toBeUndefined();
  });

  test("the hook's requestResolution resolves false and keeps the status", async () => {
    const { lib } = load('ios');
    const { result } = await renderHook(() =>
      lib.default.useLocationSettings({ priority: 100 })
    );
    let value: boolean | undefined;
    await act(async () => {
      value = await result.current[1]();
    });
    expect(value).toBe(false);
    expect(result.current[0]).toBeUndefined();
  });
});

describe('on Android', () => {
  test('checkSettings and requestResolutionSettings forward the config', async () => {
    const native = fakeNative(true);
    const { lib } = load('android', native);
    const config = { priority: 100, needBle: true };
    await expect(lib.checkSettings(config)).resolves.toBe(true);
    await expect(lib.requestResolutionSettings(config)).resolves.toBe(true);
    expect(native.checkSettings).toHaveBeenCalledWith(config);
    expect(native.requestResolutionSettings).toHaveBeenCalledWith(config);
  });

  test('addListener receives events until removed', () => {
    const { lib, emit } = load('android', fakeNative());
    const listener = jest.fn();
    const subscription = lib.addListener(listener);
    emit(false);
    subscription.remove();
    emit(true);
    expect(listener).toHaveBeenCalledTimes(1);
    expect(listener).toHaveBeenCalledWith({ locationEnabled: false });
  });

  test('once receives a single event', () => {
    const { lib, emit } = load('android', fakeNative());
    const listener = jest.fn();
    lib.once(listener);
    emit(true);
    emit(false);
    expect(listener).toHaveBeenCalledTimes(1);
    expect(listener).toHaveBeenCalledWith({ locationEnabled: true });
  });

  test('the hook reports the checked status', async () => {
    const { lib } = load('android', fakeNative(false));
    const { result } = await renderHook(() =>
      lib.useLocationSettings({ priority: 100 })
    );
    await waitFor(() => expect(result.current[0]).toBe(false));
  });

  test('the hook keeps `false` as its initial status', async () => {
    const native = fakeNative(false);
    native.checkSettings.mockReturnValue(new Promise(() => {}));
    const { lib } = load('android', native);
    const { result } = await renderHook(() =>
      lib.useLocationSettings({}, false)
    );
    expect(result.current[0]).toBe(false);
  });

  test('the hook does not check again when re-rendered with an equal config', async () => {
    const native = fakeNative(true);
    const { lib } = load('android', native);
    const { result, rerender } = await renderHook(() =>
      lib.useLocationSettings({ priority: 100, alwaysShow: true })
    );
    await waitFor(() => expect(result.current[0]).toBe(true));
    await rerender({});
    await rerender({});
    expect(native.checkSettings).toHaveBeenCalledTimes(1);
  });

  test('the hook checks again when the app comes back to the foreground', async () => {
    const native = fakeNative(true);
    const { lib, appState, appStateRemove } = load('android', native);
    const { result, unmount } = await renderHook(() =>
      lib.useLocationSettings({})
    );
    await waitFor(() => expect(result.current[0]).toBe(true));

    native.checkSettings.mockResolvedValue(false);
    await act(async () => appState('active'));
    await waitFor(() => expect(result.current[0]).toBe(false));
    expect(native.checkSettings).toHaveBeenCalledTimes(2);

    await unmount();
    expect(appStateRemove).toHaveBeenCalled();
  });

  test('requestResolution resolves with the choice and updates the status', async () => {
    const native = fakeNative(false);
    const { lib } = load('android', native);
    const { result } = await renderHook(() => lib.useLocationSettings({}));
    await waitFor(() => expect(result.current[0]).toBe(false));

    native.requestResolutionSettings.mockResolvedValue(true);
    let choice: boolean | undefined;
    await act(async () => {
      choice = await result.current[1]();
    });
    expect(choice).toBe(true);
    expect(result.current[0]).toBe(true);
  });

  test("a requestResolution of a previous config does not overwrite the new config's status", async () => {
    const native = fakeNative(false);
    const { lib } = load('android', native);
    let answerDialog!: (value: boolean) => void;
    native.requestResolutionSettings.mockReturnValue(
      new Promise<boolean>((resolve) => {
        answerDialog = resolve;
      })
    );
    const { result, rerender } = await renderHook(
      ({ priority }: { priority: number }) =>
        lib.useLocationSettings({ priority }),
      { initialProps: { priority: 102 } }
    );
    await waitFor(() => expect(result.current[0]).toBe(false));

    let choice: Promise<boolean> | undefined;
    await act(async () => {
      choice = result.current[1]();
    });
    // The config changes while the dialog is shown; its check says `false`.
    await rerender({ priority: 100 });
    await waitFor(() => expect(native.checkSettings).toHaveBeenCalledTimes(2));

    await act(async () => answerDialog(true));
    await expect(choice).resolves.toBe(true);
    expect(result.current[0]).toBe(false);
  });
});
