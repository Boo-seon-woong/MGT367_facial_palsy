const { randomUUID } = require('crypto');

function createScreeningRepository({ db }) {
  async function create({
    userId,
    label,
    probPatient,
    probNormal,
    confidence,
    threshold,
    modelVersion,
    isStub,
    notes,
  }) {
    const id = randomUUID();
    const createdAt = new Date().toISOString();

    await db.query(
      `
        INSERT INTO screening_results (
          id, user_id, label, prob_patient, prob_normal, confidence,
          threshold, model_version, is_stub, notes, created_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `,
      [
        id,
        userId,
        label,
        Number(probPatient) || 0,
        Number(probNormal) || 0,
        Number(confidence) || 0,
        Number(threshold) || 0.5,
        modelVersion || 'unknown',
        isStub ? 1 : 0,
        notes || null,
        createdAt,
      ],
    );

    return { id, created_at: createdAt };
  }

  async function listByUser(userId, { limit = 30 } = {}) {
    const { rows } = await db.query(
      `
        SELECT *
        FROM screening_results
        WHERE user_id = ?
        ORDER BY created_at DESC
        LIMIT ?
      `,
      [userId, limit],
    );
    return rows;
  }

  return {
    create,
    listByUser,
  };
}

module.exports = { createScreeningRepository };
