function createProgressRepository({ db }) {
  async function fetchProgress({ userId, days }) {
    const since = new Date(Date.now() - Number(days) * 24 * 60 * 60 * 1000).toISOString();
    const { rows } = await db.query(
      `
        SELECT
          er.exercise_type,
          COUNT(*) AS sample_count,
          AVG(er.score) AS avg_score,
          AVG(er.symmetry) AS avg_symmetry,
          AVG(er.confidence) AS avg_confidence
        FROM exercise_results er
        JOIN exercise_sessions es ON es.id = er.session_id
        WHERE es.user_id = ?
          AND er.captured_at >= ?
        GROUP BY er.exercise_type
        ORDER BY er.exercise_type ASC
      `,
      [userId, since],
    );

    return rows.map((row) => ({
      exercise_type: row.exercise_type,
      sample_count: Number(row.sample_count || 0),
      avg_score: Number(row.avg_score || 0),
      avg_symmetry: Number(row.avg_symmetry || 0),
      avg_confidence: Number(row.avg_confidence || 0),
    }));
  }

  return { fetchProgress };
}

module.exports = { createProgressRepository };
