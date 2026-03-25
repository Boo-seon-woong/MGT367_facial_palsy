const { AppError } = require('../../shared/errors/AppError');
const { clampInteger } = require('../../shared/utils/validators');

function createSelfRecordService({ checklistCatalog, selfRecordRepository }) {
  function getChecklist() {
    return {
      statusCode: 200,
      body: {
        checklist: checklistCatalog.list(),
      },
    };
  }

  async function submitRecord({ userId, payload }) {
    const { answers, notes, timestamp } = payload || {};

    if (!Array.isArray(answers) || answers.length === 0) {
      throw new AppError(400, 'answers array is required');
    }

    const normalizedAnswers = {};
    let totalScore = 0;

    for (const item of answers) {
      const questionId = item && item.question_id;
      const score = Number(item && item.score);

      if (typeof questionId !== 'string' || !Number.isFinite(score)) {
        throw new AppError(400, 'Invalid answer payload');
      }

      const safeScore = Math.max(0, Math.min(3, Math.round(score)));
      normalizedAnswers[questionId] = safeScore;
      totalScore += safeScore;
    }

    const severityLabel = checklistCatalog.classifySeverity(totalScore);
    const created = await selfRecordRepository.create({
      userId,
      totalScore,
      severityLabel,
      answers: normalizedAnswers,
      notes,
      timestamp: Number.isFinite(Number(timestamp)) ? Number(timestamp) : Date.now(),
    });

    return {
      statusCode: 201,
      body: {
        record: {
          id: created.id,
          total_score: created.total_score,
          severity_label: created.severity_label,
          answers: created.answers,
          notes: created.notes,
          created_at_ms: Date.parse(created.created_at),
        },
      },
    };
  }

  async function listHistory({ userId, limit }) {
    const safeLimit = clampInteger(limit, 1, 200, 50);
    const rows = await selfRecordRepository.listByUser(userId, { limit: safeLimit });

    return {
      statusCode: 200,
      body: {
        records: rows,
      },
    };
  }

  return {
    getChecklist,
    submitRecord,
    listHistory,
  };
}

module.exports = { createSelfRecordService };
