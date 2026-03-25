const { randomUUID } = require('crypto');

function createVerificationCodeRepository({ db }) {
  async function invalidateActiveCodes(userId) {
    const now = new Date().toISOString();
    await db.query(
      `
        UPDATE email_verification_codes
        SET consumed_at = ?
        WHERE user_id = ?
          AND consumed_at IS NULL
          AND expires_at > ?
      `,
      [now, userId, now],
    );
  }

  async function create({ userId, codeHash, expiresAt }) {
    await invalidateActiveCodes(userId);

    const id = randomUUID();
    const createdAt = new Date().toISOString();

    await db.query(
      `
        INSERT INTO email_verification_codes (
          id, user_id, code_hash, expires_at, consumed_at, created_at
        )
        VALUES (?, ?, ?, ?, NULL, ?)
      `,
      [id, userId, codeHash, new Date(expiresAt).toISOString(), createdAt],
    );

    const { rows } = await db.query(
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

  async function findLatestActiveByUser(userId) {
    const now = new Date().toISOString();
    const { rows } = await db.query(
      `
        SELECT id, user_id, code_hash, expires_at, consumed_at, created_at
        FROM email_verification_codes
        WHERE user_id = ?
          AND consumed_at IS NULL
          AND expires_at > ?
        ORDER BY created_at DESC
        LIMIT 1
      `,
      [userId, now],
    );
    return rows[0] || null;
  }

  async function consume(codeId) {
    const now = new Date().toISOString();
    await db.query(
      `
        UPDATE email_verification_codes
        SET consumed_at = ?
        WHERE id = ?
      `,
      [now, codeId],
    );
  }

  return {
    create,
    findLatestActiveByUser,
    consume,
  };
}

module.exports = { createVerificationCodeRepository };
