const path = require('path');
const { getDefaultConfig } = require('@react-native/metro-config');
const { withMetroConfig } = require('react-native-monorepo-config');

const root = path.resolve(__dirname, '..');

/**
 * Metro configuration
 * https://facebook.github.io/metro/docs/configuration
 *
 * @type {import('metro-config').MetroConfig}
 */
const config = withMetroConfig(getDefaultConfig(__dirname), {
  root,
  dirname: __dirname,
  // The root is not a Yarn workspace (it must stay publishable); the library is
  // found through the root package.json's name.
  workspaces: [],
  conditions: ['react-native-location-enabler-source'],
});

module.exports = config;
