const crypto = require('crypto');

function createVerificationCodeFactory() {
  return {
    generate() {
      const value = Math.floor(100000 + Math.random() * 900000);
      return String(value);
    },
    hash(rawCode) {
      return crypto.createHash('sha256').update(rawCode).digest('hex');
    },
  };
}

module.exports = { createVerificationCodeFactory };
