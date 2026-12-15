const path = require('path');
const pkg = require('../package.json');

// Links the library from the repository root (Android only: no podspec).
module.exports = {
  dependencies: {
    [pkg.name]: {
      root: path.join(__dirname, '..'),
      platforms: {
        ios: null,
        android: {},
      },
    },
  },
};
