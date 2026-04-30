const { randomUUID } = require('crypto');

function createTriageRepository({ db }) {
  async function create({
    userId,
    onsetAt,
    hoursSinceOnset,
    within72h,
    flags,
    redFlags,
    recommendation,
    notes,
  }) {
    const id = randomUUID();
    const createdAt = new Date().toISOString();
    const safeFlags = flags || {};

    await db.query(
      `
        INSERT INTO triage_intakes (
          id, user_id, onset_at, hours_since_onset, within_72h,
          bilateral, recurrent, vesicular_rash, hearing_loss, vertigo,
          severe_headache, arm_weakness, speech_difficulty, vision_change,
          progressive_worsening, no_improvement_3mo,
          recommendation, red_flags, notes, created_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `,
      [
        id,
        userId,
        onsetAt || null,
        Number.isFinite(hoursSinceOnset) ? Number(hoursSinceOnset) : null,
        within72h ? 1 : 0,
        safeFlags.bilateral ? 1 : 0,
        safeFlags.recurrent ? 1 : 0,
        safeFlags.vesicular_rash ? 1 : 0,
        safeFlags.hearing_loss ? 1 : 0,
        safeFlags.vertigo ? 1 : 0,
        safeFlags.severe_headache ? 1 : 0,
        safeFlags.arm_weakness ? 1 : 0,
        safeFlags.speech_difficulty ? 1 : 0,
        safeFlags.vision_change ? 1 : 0,
        safeFlags.progressive_worsening ? 1 : 0,
        safeFlags.no_improvement_3mo ? 1 : 0,
        recommendation || 'monitor',
        JSON.stringify(redFlags || []),
        notes || null,
        createdAt,
      ],
    );

    return {
      id,
      created_at: createdAt,
      notes: notes || null,
    };
  }

  async function listByUser(userId, { limit = 30 } = {}) {
    const { rows } = await db.query(
      `
        SELECT *
        FROM triage_intakes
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

module.exports = { createTriageRepository };
