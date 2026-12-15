// Jest mock with the shape of the public API (see src/types.ts).
const subscription = () => ({ remove: jest.fn() });

export const PRIORITIES = {
  HIGH_ACCURACY: 100,
  BALANCED_POWER_ACCURACY: 102,
  LOW_POWER: 104,
  NO_POWER: 105,
};
export const Priority = { ...PRIORITIES };
export const useLocationSettings = jest.fn(() => [
  undefined,
  jest.fn(() => Promise.resolve(true)),
]);
export const checkSettings = jest.fn(() => Promise.resolve(true));
export const requestResolutionSettings = jest.fn(() => Promise.resolve(true));
export const addListener = jest.fn(subscription);
export const once = jest.fn(subscription);

export default {
  PRIORITIES,
  useLocationSettings,
  checkSettings,
  requestResolutionSettings,
  addListener,
  once,
};
