const { AppError } = require('../../shared/errors/AppError');

// 모바일에서 추출된 좌우 비대칭/운동량 지표 → Sunnybrook 채점 척도로 매핑.
// 입력 단위: 0..1 사이 정규화 값 (얼굴 높이/너비 기준).
//
// 참고:
//   - Resting 항목별 0/1/2 (Sunnybrook resting items)
//   - Voluntary 표정별 1..5 (Sunnybrook voluntary movement)
//   - Synkinesis 표정별 0..3 (Sunnybrook synkinesis)
//
// 합성: composite = (sum(voluntary)*4) - (sum(resting)*5) - sum(synkinesis), clamp 0..100
//
// 임계값은 Heinrich et al (2025), Banks et al (2015), Lee et al (2021) 등에서
// MediaPipe 랜드마크 기반 자동 채점에 사용된 범위를 참조함.

function mapRestingScore(asymmetryNormalized) {
  const a = Math.abs(Number(asymmetryNormalized) || 0);
  if (a < 0.02) return 0; // 정상
  if (a < 0.05) return 1; // 경미한 비대칭
  return 2; // 뚜렷한 비대칭
}

function mapVoluntaryScore({ affectedAmplitude, unaffectedAmplitude }) {
  const u = Math.max(Number(unaffectedAmplitude) || 0, 1e-4);
  const a = Math.max(Number(affectedAmplitude) || 0, 0);
  const ratio = Math.min(a / u, 1.5);

  // SFGS voluntary: 1=운동 없음, 2=경미, 3=중등도, 4=거의 정상, 5=정상과 동일
  if (ratio < 0.05) return 1;
  if (ratio < 0.30) return 2;
  if (ratio < 0.60) return 3;
  if (ratio < 0.90) return 4;
  return 5;
}

function mapSynkinesisScore(crossActivation) {
  const v = Math.max(Number(crossActivation) || 0, 0);
  // 0=없음, 1=경미, 2=뚜렷, 3=심한 동기운동
  if (v < 0.05) return 0;
  if (v < 0.15) return 1;
  if (v < 0.30) return 2;
  return 3;
}

function detectAffectedSide({ leftAmplitudeAvg, rightAmplitudeAvg }) {
  const left = Number(leftAmplitudeAvg) || 0;
  const right = Number(rightAmplitudeAvg) || 0;
  const total = left + right;
  if (total < 1e-4) {
    return 'none';
  }
  const ratio = Math.abs(left - right) / total;
  if (ratio < 0.10) {
    return left + right < 0.05 ? 'bilateral' : 'none';
  }
  return left < right ? 'left' : 'right';
}

function clamp(value, min, max) {
  if (!Number.isFinite(value)) return min;
  return Math.min(Math.max(value, min), max);
}

function createClinicalScoringService({ clinicalCatalog, clinicalAssessmentRepository }) {
  function computeScores(payload) {
    const resting = payload.resting || {};
    const voluntary = payload.voluntary || [];
    const expressions = clinicalCatalog.listVoluntaryExpressions();

    const restingItems = [
      mapRestingScore(resting.eye_asymmetry),
      mapRestingScore(resting.cheek_asymmetry),
      mapRestingScore(resting.mouth_asymmetry),
    ];
    const restingTotal = restingItems.reduce((sum, v) => sum + v, 0); // 0..6
    const restingSymmetryScore = restingTotal * 5; // 0..20 (Sunnybrook scale)

    const voluntaryScores = [];
    const synkinesisScores = [];
    let foreheadMovementScore = 0;
    let foreheadDetected = false;
    let leftAmpAvg = 0;
    let rightAmpAvg = 0;
    let voluntaryCount = 0;

    for (const expr of expressions) {
      const measured = voluntary.find((v) => v && v.id === expr.id) || {};
      const affected = Number(measured.affected_amplitude);
      const unaffected = Number(measured.unaffected_amplitude);
      const left = Number(measured.left_amplitude);
      const right = Number(measured.right_amplitude);
      const cross = Number(measured.cross_activation);

      const v = mapVoluntaryScore({
        affectedAmplitude: Number.isFinite(affected) ? affected : Math.min(left, right),
        unaffectedAmplitude: Number.isFinite(unaffected) ? unaffected : Math.max(left, right),
      });
      const s = mapSynkinesisScore(Number.isFinite(cross) ? cross : 0);
      voluntaryScores.push(v);
      synkinesisScores.push(s);

      if (Number.isFinite(left)) leftAmpAvg += left;
      if (Number.isFinite(right)) rightAmpAvg += right;
      voluntaryCount += 1;

      if (expr.id === 'forehead_wrinkle') {
        foreheadDetected = true;
        // 이마 운동의 절대값 (양측 합)
        const leftV = Number.isFinite(left) ? left : 0;
        const rightV = Number.isFinite(right) ? right : 0;
        foreheadMovementScore = clamp((leftV + rightV) / 2, 0, 1);
      }
    }

    if (voluntaryCount > 0) {
      leftAmpAvg /= voluntaryCount;
      rightAmpAvg /= voluntaryCount;
    }

    const voluntaryTotal = voluntaryScores.reduce((sum, v) => sum + v, 0); // 5..25
    const voluntaryMovementScore = voluntaryTotal * 4; // 20..100

    const synkinesisTotal = synkinesisScores.reduce((sum, v) => sum + v, 0); // 0..15

    const compositeRaw =
      voluntaryMovementScore - restingSymmetryScore - synkinesisTotal;
    const compositeScore = clamp(compositeRaw, 0, 100);

    const hbGrade = clinicalCatalog.compositeToHouseBrackmann(compositeScore);

    const affectedSide = detectAffectedSide({
      leftAmplitudeAvg: leftAmpAvg,
      rightAmplitudeAvg: rightAmpAvg,
    });

    // 이마 보존(forehead sparing) 판정: 이마 운동은 정상에 가깝지만
    // 하부 안면(미소/오므림) 비대칭이 큰 경우 → 중추성(뇌졸중) 의심.
    const lowerFaceVoluntaryAvg =
      voluntaryScores.length > 1
        ? voluntaryScores
            .slice(1) // forehead 제외
            .reduce((sum, v) => sum + v, 0) / (voluntaryScores.length - 1)
        : 5;
    const foreheadV = voluntaryScores[0] || 5;
    const foreheadSpared =
      foreheadDetected &&
      foreheadV >= 4 && // 이마 운동이 거의 정상
      lowerFaceVoluntaryAvg < 3.0 && // 하부 안면은 분명히 약화
      affectedSide !== 'none' &&
      affectedSide !== 'bilateral';

    const redFlags = [];
    if (foreheadSpared) {
      redFlags.push('forehead_sparing');
    }

    return {
      restingItems,
      restingSymmetryScore,
      voluntaryScores,
      voluntaryMovementScore,
      synkinesisScores,
      synkinesisScore: synkinesisTotal,
      compositeScore,
      hbGrade,
      foreheadMovementScore,
      foreheadSpared,
      affectedSide,
      redFlags,
    };
  }

  function pickRecommendation({ hbGrade, redFlags, externalRecommendation }) {
    let rec = 'monitor';
    if (hbGrade >= 5) {
      rec = clinicalCatalog.escalateRecommendation(rec, 'urgent_specialist');
    } else if (hbGrade >= 3) {
      rec = clinicalCatalog.escalateRecommendation(rec, 'specialist_referral');
    }

    for (const code of redFlags) {
      const meta = clinicalCatalog.getRedFlag(code);
      if (meta && meta.action) {
        rec = clinicalCatalog.escalateRecommendation(rec, meta.action);
      }
    }

    if (externalRecommendation) {
      rec = clinicalCatalog.escalateRecommendation(rec, externalRecommendation);
    }
    return rec;
  }

  async function submitAssessment({ userId, payload }) {
    if (!payload || typeof payload !== 'object') {
      throw new AppError(400, 'Invalid clinical assessment payload');
    }

    const scores = computeScores(payload);
    const externalRedFlags = Array.isArray(payload.external_red_flags)
      ? payload.external_red_flags.filter((f) => typeof f === 'string')
      : [];
    const allRedFlags = Array.from(new Set([...scores.redFlags, ...externalRedFlags]));

    const recommendation = pickRecommendation({
      hbGrade: scores.hbGrade,
      redFlags: allRedFlags,
      externalRecommendation: typeof payload.external_recommendation === 'string'
        ? payload.external_recommendation
        : null,
    });

    const created = await clinicalAssessmentRepository.create({
      userId,
      sessionId: typeof payload.session_id === 'string' ? payload.session_id : null,
      restingSymmetryScore: scores.restingSymmetryScore,
      voluntaryMovementScore: scores.voluntaryMovementScore,
      synkinesisScore: scores.synkinesisScore,
      compositeScore: scores.compositeScore,
      hbGrade: scores.hbGrade,
      foreheadMovementScore: scores.foreheadMovementScore,
      foreheadSpared: scores.foreheadSpared,
      affectedSide: scores.affectedSide,
      redFlags: allRedFlags,
      recommendation,
      rawMetrics: {
        restingItems: scores.restingItems,
        voluntaryScores: scores.voluntaryScores,
        synkinesisScores: scores.synkinesisScores,
        rawInput: payload,
      },
      notes: typeof payload.notes === 'string' ? payload.notes : null,
    });

    return {
      statusCode: 201,
      body: {
        assessment: serialize(created, clinicalCatalog),
      },
    };
  }

  async function listHistory({ userId, limit }) {
    const safeLimit = Math.min(Math.max(parseInt(limit, 10) || 30, 1), 200);
    const rows = await clinicalAssessmentRepository.listByUser(userId, { limit: safeLimit });
    return {
      statusCode: 200,
      body: {
        assessments: rows.map((row) => serialize(row, clinicalCatalog)),
      },
    };
  }

  async function getLatest({ userId }) {
    const row = await clinicalAssessmentRepository.latestByUser(userId);
    return {
      statusCode: 200,
      body: {
        assessment: row ? serialize(row, clinicalCatalog) : null,
      },
    };
  }

  return {
    computeScores,
    pickRecommendation,
    submitAssessment,
    listHistory,
    getLatest,
  };
}

function serialize(row, clinicalCatalog) {
  const grades = clinicalCatalog.listHouseBrackmannGrades();
  const hb = grades.find((g) => g.grade === row.hb_grade) || null;
  return {
    id: row.id,
    created_at_ms: Date.parse(row.created_at) || Date.now(),
    session_id: row.session_id,
    resting_symmetry_score: row.resting_symmetry_score,
    voluntary_movement_score: row.voluntary_movement_score,
    synkinesis_score: row.synkinesis_score,
    composite_score: row.composite_score,
    hb_grade: row.hb_grade,
    hb_label: hb ? hb.label : null,
    hb_description: hb ? hb.description : null,
    forehead_movement_score: row.forehead_movement_score,
    forehead_spared: !!row.forehead_spared,
    affected_side: row.affected_side,
    red_flags: parseJson(row.red_flags) || [],
    red_flag_details: (parseJson(row.red_flags) || []).map((code) => ({
      code,
      ...(clinicalCatalog.getRedFlag(code) || {}),
    })),
    recommendation: row.recommendation,
    recommendation_label: clinicalCatalog.recommendationLabel(row.recommendation),
    raw_metrics: parseJson(row.raw_metrics),
    notes: row.notes,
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

module.exports = {
  createClinicalScoringService,
  mapRestingScore,
  mapVoluntaryScore,
  mapSynkinesisScore,
};
