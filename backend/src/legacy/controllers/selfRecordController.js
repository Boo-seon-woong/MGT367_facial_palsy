const { createSelfRecord, listSelfRecordsByUser } = require('../models/selfRecordModel');
const { classifySeverity, getChecklistTemplate } = require('../services/selfChecklistService');

function getChecklist(_req, res) {
  return res.json({ checklist: getChecklistTemplate() });
}

async function submitSelfRecord(req, res) {
  const { answers, notes, timestamp } = req.body || {};

  if (!Array.isArray(answers) || answers.length === 0) {
    return res.status(400).json({ error: 'answers array is required' });
  }

  const normalizedAnswers = {};
  let totalScore = 0;

  for (const item of answers) {
    const questionId = item?.question_id;
    const score = Number(item?.score);

    if (typeof questionId !== 'string' || !Number.isFinite(score)) {
      return res.status(400).json({ error: 'Invalid answer payload' });
    }

    const safeScore = Math.max(0, Math.min(3, Math.round(score)));
    normalizedAnswers[questionId] = safeScore;
    totalScore += safeScore;
  }

  const severityLabel = classifySeverity(totalScore);
  const created = await createSelfRecord({
    userId: req.user.id,
    totalScore,
    severityLabel,
    answers: normalizedAnswers,
    notes,
    timestamp: Number.isFinite(Number(timestamp))
      ? Number(timestamp)
      : Date.now(),
  });

  return res.status(201).json({
    record: {
      id: created.id,
      total_score: created.total_score,
      severity_label: created.severity_label,
      answers: created.answers,
      notes: created.notes,
      created_at_ms: Date.parse(created.created_at),
    },
  });
}

async function listSelfRecordHistory(req, res) {
  const limit = Number(req.query.limit || 50);
  const safeLimit = Number.isFinite(limit) ? Math.min(Math.max(limit, 1), 200) : 50;

  const rows = await listSelfRecordsByUser(req.user.id, { limit: safeLimit });

  return res.json({
    records: rows,
  });
}

module.exports = {
  getChecklist,
  submitSelfRecord,
  listSelfRecordHistory,
};
