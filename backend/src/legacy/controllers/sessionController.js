const {
  addExerciseResult,
  createSession,
  isSessionOwnedByUser,
} = require('../models/sessionModel');

async function startSession(req, res) {
  const { device_id: deviceId } = req.body || {};

  const session = await createSession({ userId: req.user.id, deviceId });

  return res.status(201).json({
    session_id: session.id,
    started_at: session.started_at,
  });
}

async function submitResult(req, res) {
  const {
    session_id: sessionId,
    exercise,
    score,
    symmetry,
    confidence,
    motion_amplitude: motionAmplitude,
    left_activation: leftActivation,
    right_activation: rightActivation,
    timestamp,
  } = req.body || {};

  if (
    typeof sessionId !== 'string' ||
    typeof exercise !== 'string' ||
    typeof score !== 'number' ||
    typeof symmetry !== 'number' ||
    typeof timestamp !== 'number'
  ) {
    return res.status(400).json({ error: 'Invalid payload' });
  }

  const owned = await isSessionOwnedByUser(sessionId, req.user.id);
  if (!owned) {
    return res.status(403).json({ error: 'Session ownership mismatch' });
  }

  const created = await addExerciseResult({
    sessionId,
    exerciseType: exercise,
    score,
    symmetry,
    confidence: typeof confidence === 'number' ? confidence : null,
    motionAmplitude: typeof motionAmplitude === 'number' ? motionAmplitude : null,
    leftActivation: typeof leftActivation === 'number' ? leftActivation : null,
    rightActivation: typeof rightActivation === 'number' ? rightActivation : null,
    capturedAt: timestamp,
  });

  return res.status(201).json({ result_id: created.id });
}

module.exports = {
  startSession,
  submitResult,
};
