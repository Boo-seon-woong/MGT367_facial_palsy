const { randomUUID } = require('crypto');

const { pool } = require('../db/pool');

function normalizeUser(row) {
  if (!row) {
    return null;
  }
  return {
    ...row,
    email_verified: Boolean(row.email_verified),
  };
}

async function createUser({ email, passwordHash, displayName, emailVerified = false }) {
  const id = randomUUID();
  const now = new Date().toISOString();
  const query = `
    INSERT INTO users (
      id, email, password_hash, display_name,
      email_verified, verified_at, updated_at, created_at
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
  `;
  const values = [
    id,
    email,
    passwordHash,
    displayName || null,
    emailVerified ? 1 : 0,
    emailVerified ? now : null,
    now,
    now,
  ];
  await pool.query(query, values);
  return findUserById(id);
}

async function findUserByEmail(email) {
  const query = `
    SELECT id, email, password_hash, display_name, email_verified, verified_at, created_at
    FROM users
    WHERE email = ?
    LIMIT 1
  `;
  const { rows } = await pool.query(query, [email]);
  return normalizeUser(rows[0] || null);
}

async function findUserById(userId) {
  const query = `
    SELECT id, email, display_name, email_verified, verified_at, created_at
    FROM users
    WHERE id = ?
    LIMIT 1
  `;
  const { rows } = await pool.query(query, [userId]);
  return normalizeUser(rows[0] || null);
}

async function markUserVerified(userId) {
  const now = new Date().toISOString();
  const query = `
    UPDATE users
    SET email_verified = 1,
        verified_at = ?,
        updated_at = ?
    WHERE id = ?
  `;
  await pool.query(query, [now, now, userId]);
  return findUserById(userId);
}

module.exports = {
  createUser,
  findUserByEmail,
  findUserById,
  markUserVerified,
};
