const { randomUUID } = require('crypto');

function normalizeUser(row) {
  if (!row) {
    return null;
  }
  return {
    ...row,
    email_verified: Boolean(row.email_verified),
  };
}

function createUserRepository({ db }) {
  async function create({ email, passwordHash, displayName, emailVerified = false }) {
    const id = randomUUID();
    const now = new Date().toISOString();

    await db.query(
      `
        INSERT INTO users (
          id, email, password_hash, display_name,
          email_verified, verified_at, updated_at, created_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      `,
      [
        id,
        email,
        passwordHash,
        displayName || null,
        emailVerified ? 1 : 0,
        emailVerified ? now : null,
        now,
        now,
      ],
    );

    return findById(id);
  }

  async function findByEmail(email) {
    const { rows } = await db.query(
      `
        SELECT id, email, password_hash, display_name, email_verified, verified_at, created_at
        FROM users
        WHERE email = ?
        LIMIT 1
      `,
      [email],
    );
    return normalizeUser(rows[0] || null);
  }

  async function findById(userId) {
    const { rows } = await db.query(
      `
        SELECT id, email, display_name, email_verified, verified_at, created_at
        FROM users
        WHERE id = ?
        LIMIT 1
      `,
      [userId],
    );
    return normalizeUser(rows[0] || null);
  }

  async function markVerified(userId) {
    const now = new Date().toISOString();
    await db.query(
      `
        UPDATE users
        SET email_verified = 1,
            verified_at = ?,
            updated_at = ?
        WHERE id = ?
      `,
      [now, now, userId],
    );
    return findById(userId);
  }

  return {
    create,
    findByEmail,
    findById,
    markVerified,
  };
}

module.exports = { createUserRepository };
