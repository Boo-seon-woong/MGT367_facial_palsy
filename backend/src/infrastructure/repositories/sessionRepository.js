const { randomUUID } = require('crypto');

function createSessionRepository({ db }) {
  async function createSession({ userId, deviceId }) {
    const id = randomUUID();
    const startedAt = new Date().toISOString();

    await db.query(
      `
        INSERT INTO exercise_sessions (id, user_id, device_id, started_at)
        VALUES (?, ?, ?, ?)
      `,
      [id, userId, deviceId || null, startedAt],
    );

    return {
      id,
      user_id: userId,
      device_id: deviceId || null,
      started_at: startedAt,
    };
  }

  async function isOwnedByUser(sessionId, userId) {
    const { rows } = await db.query(
      `
        SELECT id
        FROM exercise_sessions
        WHERE id = ? AND user_id = ?
        LIMIT 1
      `,
      [sessionId, userId],
    );
    return rows.length > 0;
  }

  async function addExerciseResult({
    sessionId,
    exerciseType,
    score,
    symmetry,
    confidence,
    motionAmplitude,
    leftActivation,
    rightActivation,
    capturedAt,
  }) {
    const id = randomUUID();
    const capturedAtNumber = Number(capturedAt);
    const capturedAtIso = Number.isFinite(capturedAtNumber)
      ? new Date(capturedAtNumber).toISOString()
      : new Date().toISOString();

    await db.query(
      `
        INSERT INTO exercise_results (
          id, session_id, exercise_type, score, symmetry, confidence,
          motion_amplitude, left_activation, right_activation, captured_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `,
      [
        id,
        sessionId,
        exerciseType,
        score,
        symmetry,
        confidence,
        motionAmplitude,
        leftActivation,
        rightActivation,
        capturedAtIso,
      ],
    );

    return { id };
  }

  return {
    createSession,
    isOwnedByUser,
    addExerciseResult,
  };
}

module.exports = { createSessionRepository };
