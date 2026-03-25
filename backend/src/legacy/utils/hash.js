const bcrypt = require('bcryptjs');

const SALT_ROUNDS = 10;

async function hashPassword(rawPassword) {
  return bcrypt.hash(rawPassword, SALT_ROUNDS);
}

async function comparePassword(rawPassword, passwordHash) {
  return bcrypt.compare(rawPassword, passwordHash);
}

module.exports = {
  hashPassword,
  comparePassword,
};
