/**
 * Quality of service of the location request the settings are checked against.
 * The values are Play Services' `Priority` constants.
 */
export enum Priority {
  HIGH_ACCURACY = 100,
  BALANCED_POWER_ACCURACY = 102,
  LOW_POWER = 104,
  NO_POWER = 105,
}

export type Priorities = {
  /**
   * Request the most accurate locations available.
   */
  HIGH_ACCURACY: Priority.HIGH_ACCURACY;

  /**
   * Request "block" level accuracy.
   */
  BALANCED_POWER_ACCURACY: Priority.BALANCED_POWER_ACCURACY;

  /**
   * Request "city" level accuracy.
   */
  LOW_POWER: Priority.LOW_POWER;

  /**
   * Request the best accuracy possible with zero additional power consumption.
   */
  NO_POWER: Priority.NO_POWER;
};

export type Config = {
  /**
   * Accuracy the app needs. Defaults to `BALANCED_POWER_ACCURACY`.
   */
  priority?: Priority;

  /**
   * Whether or not location is required by the calling app in order to continue.
   * Set this to true if location is required to continue and false if having location provides
   * better results, but is not required. This changes the wording/appearance of the dialog accordingly.
   * Defaults to `false`.
   */
  alwaysShow?: boolean;

  /**
   * Sets whether the client wants BLE scan to be enabled.
   * When this flag is set to true, if the platform supports BLE scan mode and Bluetooth is off,
   * the dialog will prompt the user to enable BLE scan. If the platform doesn't support BLE scan mode,
   * the dialog will prompt to enable Bluetooth. Defaults to `false`.
   */
  needBle?: boolean;
};

export type Listener = (args: { locationEnabled: boolean }) => void;

/**
 * Handle returned by `addListener` and `once`, on every platform.
 */
export type Subscription = { remove(): void };

/**
 * `undefined` until the first check has answered.
 */
export type LocationStatus = boolean | undefined;

export type LocationSettings = [LocationStatus, () => Promise<boolean>];

export interface LocationEnablerType {
  /**
   * Quality of service levels for the location request.
   * If your application wants high accuracy location it should set priority to 'HIGH_ACCURACY'.
   * If you want negligible power impact, but to still receive location updates when available,
   * then set priority to 'NO_POWER'.
   */
  PRIORITIES: Priorities;

  /**
   * Hook giving the device's location settings status (`true` / `false`, `undefined` until
   * known) and a function that shows the dialog to turn them on. The status is checked again
   * when the app comes back to the foreground. The latest request sets the status: the answer
   * of a dialog shown for a previous `config` does not overwrite the current config's status.
   *
   * @param config - settings the app needs
   * @param initial - status to start with before the first check
   * @returns LocationSettings - `[enabled, requestResolution]`
   */
  useLocationSettings(
    config: Config,
    initial?: LocationStatus
  ): LocationSettings;

  /**
   * Checks whether the device's location settings satisfy `config`.
   * Also emits `onChangeLocationSettings` with the same value. Resolves `false` on iOS and
   * when `config` is invalid (a value of the wrong type, a priority not in {@link Priority}).
   *
   * @param config - settings the app needs
   * @returns whether the settings are satisfied
   */
  checkSettings(config: Config): Promise<boolean>;

  /**
   * Shows Play Services' dialog where the user can turn location on, when the settings can be
   * resolved. Resolves `true` at once if they are already satisfied, otherwise with the user's
   * choice (`false` when the dialog is declined, cannot be shown, or its activity goes away
   * before answering). Also emits `onChangeLocationSettings`. Resolves `false` on iOS and when
   * `config` is invalid.
   *
   * A call made while the dialog is shown, whose settings also need the dialog, does not open
   * a second one: once the dialog closes, it resolves with whether its own `config` is then
   * satisfied.
   *
   * @param config - settings the app needs
   * @returns whether the settings are satisfied after the dialog
   */
  requestResolutionSettings(config: Config): Promise<boolean>;

  /**
   * Adds a listener invoked each time `onChangeLocationSettings` is emitted.
   * On iOS nothing is emitted and the subscription does nothing.
   *
   * @param listener - Function to invoke when the event is emitted
   * @param context - Optional context object to use when invoking the listener
   */
  addListener(listener: Listener, context?: unknown): Subscription;

  /**
   * Similar to addListener, except that the listener is removed after it is
   * invoked once.
   *
   * @param listener - Function to invoke only once when the event is emitted
   * @param context - Optional context object to use when invoking the listener
   */
  once(listener: Listener, context?: unknown): Subscription;
}
