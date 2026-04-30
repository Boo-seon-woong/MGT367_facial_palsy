const { randomUUID } = require('crypto');

function createClinicalAssessmentRepository({ db }) {
  async function create({
    userId,
    sessionId,
    restingSymmetryScore,
    voluntaryMovementScore,
    synkinesisScore,
    compositeScore,
    hbGrade,
    foreheadMovementScore,
    foreheadSpared,
    affectedSide,
    redFlags,
    recommendation,
    rawMetrics,
    notes,
  }) {
    const id = randomUUID();
    const createdAt = new Date().toISOString();
    await db.query(
      `
        INSERT INTO clinical_assessments (
          id, user_id, session_id,
          resting_symmetry_score, voluntary_movement_score, synkinesis_score,
          composite_score, hb_grade,
          forehead_movement_score, forehead_spared,
          affected_side, red_flags, recommendation, raw_metrics, notes, created_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `,
      [
        id,
        userId,
        sessionId || null,
        Number(restingSymmetryScore) || 0,
        Number(voluntaryMovementScore) || 0,
        Number(synkinesisScore) || 0,
        Number(compositeScore) || 0,
        Number(hbGrade) || 6,
        Number(foreheadMovementScore) || 0,
        foreheadSpared ? 1 : 0,
        affectedSide || null,
        JSON.stringify(redFlags || []),
        recommendation || 'monitor',
        rawMetrics ? JSON.stringify(rawMetrics) : null,
        notes || null,
        createdAt,
      ],
    );

    return {
      id,
      user_id: userId,
      session_id: sessionId || null,
      resting_symmetry_score: Number(restingSymmetryScore) || 0,
      voluntary_movement_score: Number(voluntaryMovementScore) || 0,
      synkinesis_score: Number(synkinesisScore) || 0,
      composite_score: Number(compositeScore) || 0,
      hb_grade: Number(hbGrade) || 6,
      forehead_movement_score: Number(foreheadMovementScore) || 0,
      forehead_spared: foreheadSpared ? 1 : 0,
      affected_side: affectedSide || null,
      red_flags: JSON.stringify(redFlags || []),
      recommendation: recommendation || 'monitor',
      raw_metrics: rawMetrics ? JSON.stringify(rawMetrics) : null,
      notes: notes || null,
      created_at: createdAt,
    };
  }

  async function listByUser(userId, { limit = 30 } = {}) {
    const { rows } = await db.query(
      `
        SELECT *
        FROM clinical_assessments
        WHERE user_id = ?
        ORDER BY created_at DESC
        LIMIT ?
      `,
      [userId, limit],
    );
    return rows;
  }

  async function latestByUser(userId) {
    const { rows } = await db.query(
      `
        SELECT *
        FROM clinical_assessments
        WHERE user_id = ?
        ORDER BY created_at DESC
        LIMIT 1
      `,
      [userId],
    );
    return rows[0] || null;
  }

  return {
    create,
    listByUser,
    latestByUser,
  };
}

module.exports = { createClinicalAssessmentRepository };
