const { randomUUID } = require('crypto');

const { pool } = require('../db/pool');

async function createSession({ userId, deviceId }) {
  const id = randomUUID();
  const startedAt = new Date().toISOString();
  const query = `
    INSERT INTO exercise_sessions (id, user_id, device_id, started_at)
    VALUES (?, ?, ?, ?)
  `;
  const values = [id, userId, deviceId || null, startedAt];
  await pool.query(query, values);
  return {
    id,
    user_id: userId,
    device_id: deviceId || null,
    started_at: startedAt,
  };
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
  const query = `
    INSERT INTO exercise_results (
      id, session_id, exercise_type, score, symmetry, confidence,
      motion_amplitude, left_activation, right_activation, captured_at
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `;

  const values = [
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
  ];

  await pool.query(query, values);
  return { id };
}

async function isSessionOwnedByUser(sessionId, userId) {
  const query = `
    SELECT id
    FROM exercise_sessions
    WHERE id = ? AND user_id = ?
    LIMIT 1
  `;
  const { rows } = await pool.query(query, [sessionId, userId]);
  return rows.length > 0;
}

module.exports = {
  createSession,
  addExerciseResult,
  isSessionOwnedByUser,
};
