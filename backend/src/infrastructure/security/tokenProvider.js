const jwt = require('jsonwebtoken');

function createTokenProvider({ secret, expiresIn }) {
  return {
    sign(payload) {
      return jwt.sign(payload, secret, { expiresIn });
    },
    verify(token) {
      return jwt.verify(token, secret);
    },
  };
}

module.exports = { createTokenProvider };
