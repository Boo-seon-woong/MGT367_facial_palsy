const { randomUUID } = require('crypto');

function parseAnswers(value) {
  if (typeof value !== 'string') {
    return value;
  }

  try {
    return JSON.parse(value);
  } catch (_) {
    return {};
  }
}

function createSelfRecordRepository({ db }) {
  async function create({ userId, totalScore, severityLabel, answers, notes, timestamp }) {
    const id = randomUUID();
    const timestampNumber = Number(timestamp);
    const createdAt = Number.isFinite(timestampNumber)
      ? new Date(timestampNumber).toISOString()
      : new Date().toISOString();

    await db.query(
      `
        INSERT INTO self_assessment_records (
          id, user_id, total_score, severity_label, answers, notes, created_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?)
      `,
      [id, userId, totalScore, severityLabel, JSON.stringify(answers), notes || null, createdAt],
    );

    const { rows } = await db.query(
      `
        SELECT id, user_id, total_score, severity_label, answers, notes, created_at
        FROM self_assessment_records
        WHERE id = ?
        LIMIT 1
      `,
      [id],
    );

    if (!rows[0]) {
      return null;
    }

    return {
      ...rows[0],
      answers: parseAnswers(rows[0].answers),
    };
  }

  async function listByUser(userId, { limit = 100 } = {}) {
    const { rows } = await db.query(
      `
        SELECT id, user_id, total_score, severity_label, answers, notes, created_at
        FROM self_assessment_records
        WHERE user_id = ?
        ORDER BY created_at DESC
        LIMIT ?
      `,
      [userId, limit],
    );

    return rows.map((row) => ({
      id: row.id,
      user_id: row.user_id,
      total_score: Number(row.total_score || 0),
      severity_label: row.severity_label,
      answers: parseAnswers(row.answers),
      notes: row.notes,
      created_at_ms: Date.parse(row.created_at),
    }));
  }

  return {
    create,
    listByUser,
  };
}

module.exports = { createSelfRecordRepository };
