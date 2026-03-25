const { randomUUID } = require('crypto');

const { pool } = require('../db/pool');

async function invalidateActiveCodes(userId) {
  const now = new Date().toISOString();
  const query = `
    UPDATE email_verification_codes
    SET consumed_at = ?
    WHERE user_id = ?
      AND consumed_at IS NULL
      AND expires_at > ?
  `;

  await pool.query(query, [now, userId, now]);
}

async function createVerificationCode({ userId, codeHash, expiresAt }) {
  await invalidateActiveCodes(userId);

  const id = randomUUID();
  const createdAt = new Date().toISOString();
  const query = `
    INSERT INTO email_verification_codes (
      id, user_id, code_hash, expires_at, consumed_at, created_at
    )
    VALUES (?, ?, ?, ?, NULL, ?)
  `;

  const values = [id, userId, codeHash, new Date(expiresAt).toISOString(), createdAt];
  await pool.query(query, values);

  const { rows } = await pool.query(
    `
      SELECT id, user_id, code_hash, expires_at, consumed_at, created_at
      FROM email_verification_codes
      WHERE id = ?
      LIMIT 1
    `,
    [id],
  );
  return rows[0] || null;
}

async function findLatestActiveCodeByUser(userId) {
  const now = new Date().toISOString();
  const query = `
    SELECT id, user_id, code_hash, expires_at, consumed_at, created_at
    FROM email_verification_codes
    WHERE user_id = ?
      AND consumed_at IS NULL
      AND expires_at > ?
    ORDER BY created_at DESC
    LIMIT 1
  `;

  const { rows } = await pool.query(query, [userId, now]);
  return rows[0] || null;
}

async function consumeCode(codeId) {
  const now = new Date().toISOString();
  const query = `
    UPDATE email_verification_codes
    SET consumed_at = ?
    WHERE id = ?
  `;

  await pool.query(query, [now, codeId]);
}

module.exports = {
  createVerificationCode,
  findLatestActiveCodeByUser,
  consumeCode,
};
