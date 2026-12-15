import { useCallback, useEffect, useState } from 'react';
import {
  AppState,
  NativeEventEmitter,
  NativeModules,
  Platform,
} from 'react-native';
import { Priority } from './types';
import type {
  Config,
  Listener,
  LocationEnablerType,
  LocationSettings,
  LocationStatus,
  Priorities,
  Subscription,
} from './types';

export { Priority } from './types';
export type {
  Config,
  Listener,
  LocationEnablerType,
  LocationSettings,
  LocationStatus,
  Priorities,
  Subscription,
} from './types';

const EVENT_NAME = 'onChangeLocationSettings';

type LocationEvent = Parameters<Listener>[0];

type NativeLocationEnabler = {
  checkSettings(config: Config): Promise<boolean>;
  requestResolutionSettings(config: Config): Promise<boolean>;
  addListener(eventName: string): void;
  removeListeners(count: number): void;
};

// Android only: on iOS (or when the module is not linked) every call is a no-op.
const nativeModule: NativeLocationEnabler | undefined =
  Platform.OS === 'android' ? NativeModules.LocationEnabler : undefined;

if (Platform.OS === 'android' && !nativeModule) {
  console.warn(
    'react-native-location-enabler: the native module is not linked. Rebuild the app after installing the package.'
  );
}

const emitter = nativeModule ? new NativeEventEmitter(nativeModule) : undefined;

const noopSubscription: Subscription = { remove() {} };

/**
 * Quality of service levels; equal to Play Services' `Priority` constants.
 */
export const PRIORITIES: Priorities = {
  HIGH_ACCURACY: Priority.HIGH_ACCURACY,
  BALANCED_POWER_ACCURACY: Priority.BALANCED_POWER_ACCURACY,
  LOW_POWER: Priority.LOW_POWER,
  NO_POWER: Priority.NO_POWER,
};

export function checkSettings(config: Config): Promise<boolean> {
  return nativeModule
    ? nativeModule.checkSettings(config)
    : Promise.resolve(false);
}

export function requestResolutionSettings(config: Config): Promise<boolean> {
  return nativeModule
    ? nativeModule.requestResolutionSettings(config)
    : Promise.resolve(false);
}

export function addListener(
  listener: Listener,
  context?: unknown
): Subscription {
  if (!emitter) return noopSubscription;
  return emitter.addListener(EVENT_NAME, (event) =>
    listener.call(context, event as LocationEvent)
  );
}

export function once(listener: Listener, context?: unknown): Subscription {
  if (!emitter) return noopSubscription;
  // NativeEventEmitter has no `once` since React Native 0.65.
  const subscription = emitter.addListener(EVENT_NAME, (event) => {
    subscription.remove();
    listener.call(context, event as LocationEvent);
  });
  return subscription;
}

export function useLocationSettings(
  config: Config,
  initial?: LocationStatus
): LocationSettings {
  const [enabled, setEnabled] = useState<LocationStatus>(initial);
  const { priority, alwaysShow, needBle } = config;

  useEffect(() => {
    if (!nativeModule) return undefined;
    const settings: Config = { priority, alwaysShow, needBle };
    let active = true;
    let latest = 0;

    const check = () => {
      const id = ++latest;
      checkSettings(settings).then(
        (value) => {
          if (active && id === latest) setEnabled(value);
        },
        () => {}
      );
    };

    check();
    // The user can change the settings while the app is in the background.
    const appState = AppState.addEventListener('change', (state) => {
      if (state === 'active') check();
    });

    return () => {
      active = false;
      appState.remove();
    };
  }, [priority, alwaysShow, needBle]);

  const requestResolution = useCallback(
    () =>
      requestResolutionSettings({ priority, alwaysShow, needBle }).then(
        (value) => {
          if (nativeModule) setEnabled(value);
          return value;
        }
      ),
    [priority, alwaysShow, needBle]
  );

  return [enabled, requestResolution];
}

const LocationEnabler: LocationEnablerType = {
  PRIORITIES,
  useLocationSettings,
  checkSettings,
  requestResolutionSettings,
  addListener,
  once,
};

export default LocationEnabler;
