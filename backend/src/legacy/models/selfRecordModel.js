const { randomUUID } = require('crypto');

const { pool } = require('../db/pool');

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

async function createSelfRecord({
  userId,
  totalScore,
  severityLabel,
  answers,
  notes,
  timestamp,
}) {
  const id = randomUUID();
  const timestampNumber = Number(timestamp);
  const createdAt = Number.isFinite(timestampNumber)
    ? new Date(timestampNumber).toISOString()
    : new Date().toISOString();
  const query = `
    INSERT INTO self_assessment_records (
      id, user_id, total_score, severity_label, answers, notes, created_at
    )
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `;

  const values = [
    id,
    userId,
    totalScore,
    severityLabel,
    JSON.stringify(answers),
    notes || null,
    createdAt,
  ];

  await pool.query(query, values);

  const { rows } = await pool.query(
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

async function listSelfRecordsByUser(userId, { limit = 100 } = {}) {
  const query = `
    SELECT id, user_id, total_score, severity_label, answers, notes, created_at
    FROM self_assessment_records
    WHERE user_id = ?
    ORDER BY created_at DESC
    LIMIT ?
  `;

  const { rows } = await pool.query(query, [userId, limit]);
  return rows.map((row) => ({
    id: row.id,
    user_id: row.user_id,
    total_score: row.total_score,
    severity_label: row.severity_label,
    answers: parseAnswers(row.answers),
    notes: row.notes,
    created_at_ms: Date.parse(row.created_at),
  }));
}

module.exports = {
  createSelfRecord,
  listSelfRecordsByUser,
};
