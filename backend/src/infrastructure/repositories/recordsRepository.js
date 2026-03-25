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

function createRecordsRepository({ db }) {
  async function listDiagnosisRecordsByUser(userId, { days = 30, limit = 200 } = {}) {
    const since = new Date(Date.now() - Number(days) * 24 * 60 * 60 * 1000).toISOString();
    const { rows } = await db.query(
      `
        SELECT
          er.id,
          er.exercise_type AS exercise,
          er.score AS avg_score,
          er.symmetry AS avg_symmetry,
          er.captured_at
        FROM exercise_results er
        JOIN exercise_sessions es ON es.id = er.session_id
        WHERE es.user_id = ?
          AND er.captured_at >= ?
        ORDER BY er.captured_at DESC
        LIMIT ?
      `,
      [userId, since, limit],
    );

    return rows.map((row) => ({
      id: row.id,
      exercise: row.exercise,
      avg_score: Number(row.avg_score || 0),
      avg_symmetry: Number(row.avg_symmetry || 0),
      sample_count: 1,
      created_at_ms: Date.parse(row.captured_at),
    }));
  }

  async function listSelfRecordsByUser(userId, { days = 30, limit = 200 } = {}) {
    const since = new Date(Date.now() - Number(days) * 24 * 60 * 60 * 1000).toISOString();
    const { rows } = await db.query(
      `
        SELECT id, total_score, severity_label, answers, notes, created_at
        FROM self_assessment_records
        WHERE user_id = ?
          AND created_at >= ?
        ORDER BY created_at DESC
        LIMIT ?
      `,
      [userId, since, limit],
    );

    return rows.map((row) => ({
      id: row.id,
      total_score: Number(row.total_score || 0),
      severity_label: row.severity_label,
      answers: parseAnswers(row.answers),
      notes: row.notes,
      created_at_ms: Date.parse(row.created_at),
    }));
  }

  return {
    listDiagnosisRecordsByUser,
    listSelfRecordsByUser,
  };
}

module.exports = { createRecordsRepository };
