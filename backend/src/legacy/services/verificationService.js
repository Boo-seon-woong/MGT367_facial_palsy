const crypto = require('crypto');

function generateVerificationCode() {
  const value = Math.floor(100000 + Math.random() * 900000);
  return String(value);
}

function hashVerificationCode(code) {
  return crypto.createHash('sha256').update(code).digest('hex');
}

module.exports = {
  generateVerificationCode,
  hashVerificationCode,
};
