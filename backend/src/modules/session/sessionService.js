const { AppError } = require('../../shared/errors/AppError');

function createSessionService({ sessionRepository }) {
  async function startSession({ userId, deviceId }) {
    const session = await sessionRepository.createSession({ userId, deviceId });
    return {
      statusCode: 201,
      body: {
        session_id: session.id,
        started_at: session.started_at,
      },
    };
  }

  async function submitResult({ userId, payload }) {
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
    } = payload || {};

    if (
      typeof sessionId !== 'string' ||
      typeof exercise !== 'string' ||
      typeof score !== 'number' ||
      typeof symmetry !== 'number' ||
      typeof timestamp !== 'number'
    ) {
      throw new AppError(400, 'Invalid payload');
    }

    const owned = await sessionRepository.isOwnedByUser(sessionId, userId);
    if (!owned) {
      throw new AppError(403, 'Session ownership mismatch');
    }

    const created = await sessionRepository.addExerciseResult({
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

    return {
      statusCode: 201,
      body: {
        result_id: created.id,
      },
    };
  }

  return {
    startSession,
    submitResult,
  };
}

module.exports = { createSessionService };
