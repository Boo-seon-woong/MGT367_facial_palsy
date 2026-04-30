const { AppError } = require('../../shared/errors/AppError');

// 발병 시점 + 동반 증상 기반 응급 트리아지.
// 출처: AAO-HNS Bell's palsy guideline (2013, 2023 update),
//       FAST 뇌졸중 신호 (Face/Arm/Speech/Time),
//       NICE Bell's palsy guidance (2024).

function hoursSince(onsetIso) {
  if (!onsetIso) return null;
  const t = Date.parse(onsetIso);
  if (!Number.isFinite(t)) return null;
  const diffMs = Date.now() - t;
  if (diffMs < 0) return 0;
  return diffMs / (1000 * 60 * 60);
}

function asBool(value) {
  if (value === true || value === 1 || value === '1') return true;
  if (typeof value === 'string') return value.toLowerCase() === 'true';
  return false;
}

function createTriageService({ clinicalCatalog, triageRepository }) {
  function evaluate(payload) {
    const onsetAt = typeof payload.onset_at === 'string' ? payload.onset_at : null;
    const hours = hoursSince(onsetAt);
    const within72h = hours !== null && hours <= 72;

    const flags = {
      bilateral: asBool(payload.bilateral),
      recurrent: asBool(payload.recurrent),
      vesicular_rash: asBool(payload.vesicular_rash),
      hearing_loss: asBool(payload.hearing_loss),
      vertigo: asBool(payload.vertigo),
      severe_headache: asBool(payload.severe_headache),
      arm_weakness: asBool(payload.arm_weakness),
      speech_difficulty: asBool(payload.speech_difficulty),
      vision_change: asBool(payload.vision_change),
      progressive_worsening: asBool(payload.progressive_worsening),
      no_improvement_3mo: asBool(payload.no_improvement_3mo),
    };

    const redFlags = [];
    for (const [key, present] of Object.entries(flags)) {
      if (present && clinicalCatalog.getRedFlag(key)) {
        redFlags.push(key);
      }
    }
    if (within72h) {
      redFlags.push('within_72h_window');
    }

    let recommendation = 'monitor';
    for (const code of redFlags) {
      const meta = clinicalCatalog.getRedFlag(code);
      if (meta && meta.action) {
        recommendation = clinicalCatalog.escalateRecommendation(recommendation, meta.action);
      }
    }

    return {
      onset_at: onsetAt,
      hours_since_onset: hours,
      within_72h: within72h,
      flags,
      red_flags: redFlags,
      recommendation,
      recommendation_label: clinicalCatalog.recommendationLabel(recommendation),
    };
  }

  async function submitIntake({ userId, payload }) {
    if (!payload || typeof payload !== 'object') {
      throw new AppError(400, 'Invalid triage payload');
    }

    const evaluation = evaluate(payload);

    const created = await triageRepository.create({
      userId,
      onsetAt: evaluation.onset_at,
      hoursSinceOnset: evaluation.hours_since_onset,
      within72h: evaluation.within_72h,
      flags: evaluation.flags,
      redFlags: evaluation.red_flags,
      recommendation: evaluation.recommendation,
      notes: typeof payload.notes === 'string' ? payload.notes : null,
    });

    return {
      statusCode: 201,
      body: {
        intake: {
          id: created.id,
          created_at_ms: Date.parse(created.created_at) || Date.now(),
          ...evaluation,
          red_flag_details: evaluation.red_flags.map((code) => ({
            code,
            ...(clinicalCatalog.getRedFlag(code) || {}),
          })),
          notes: created.notes,
        },
      },
    };
  }

  function previewIntake({ payload }) {
    const evaluation = evaluate(payload || {});
    return {
      statusCode: 200,
      body: {
        ...evaluation,
        red_flag_details: evaluation.red_flags.map((code) => ({
          code,
          ...(clinicalCatalog.getRedFlag(code) || {}),
        })),
      },
    };
  }

  async function listHistory({ userId, limit }) {
    const safeLimit = Math.min(Math.max(parseInt(limit, 10) || 30, 1), 200);
    const rows = await triageRepository.listByUser(userId, { limit: safeLimit });
    return {
      statusCode: 200,
      body: {
        intakes: rows.map((row) => serialize(row, clinicalCatalog)),
      },
    };
  }

  return {
    evaluate,
    submitIntake,
    previewIntake,
    listHistory,
  };
}

function parseJson(value) {
  if (value == null) return null;
  if (typeof value !== 'string') return value;
  try {
    return JSON.parse(value);
  } catch (_) {
    return null;
  }
}

function serialize(row, clinicalCatalog) {
  const redFlags = parseJson(row.red_flags) || [];
  return {
    id: row.id,
    created_at_ms: Date.parse(row.created_at) || Date.now(),
    onset_at: row.onset_at,
    hours_since_onset: row.hours_since_onset,
    within_72h: !!row.within_72h,
    flags: {
      bilateral: !!row.bilateral,
      recurrent: !!row.recurrent,
      vesicular_rash: !!row.vesicular_rash,
      hearing_loss: !!row.hearing_loss,
      vertigo: !!row.vertigo,
      severe_headache: !!row.severe_headache,
      arm_weakness: !!row.arm_weakness,
      speech_difficulty: !!row.speech_difficulty,
      vision_change: !!row.vision_change,
      progressive_worsening: !!row.progressive_worsening,
      no_improvement_3mo: !!row.no_improvement_3mo,
    },
    red_flags: redFlags,
    red_flag_details: redFlags.map((code) => ({
      code,
      ...(clinicalCatalog.getRedFlag(code) || {}),
    })),
    recommendation: row.recommendation,
    recommendation_label: clinicalCatalog.recommendationLabel(row.recommendation),
    notes: row.notes,
  };
}

module.exports = { createTriageService };
