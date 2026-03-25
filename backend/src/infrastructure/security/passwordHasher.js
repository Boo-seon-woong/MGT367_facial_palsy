const bcrypt = require('bcryptjs');

function createPasswordHasher({ rounds = 10 } = {}) {
  return {
    async hash(rawPassword) {
      return bcrypt.hash(rawPassword, rounds);
    },
    async compare(rawPassword, passwordHash) {
      return bcrypt.compare(rawPassword, passwordHash);
    },
  };
}

module.exports = { createPasswordHasher };
