const { clampInteger } = require('../../shared/utils/validators');

function toDayKey(timestampMs) {
  const date = new Date(Number(timestampMs));
  return date.toISOString().slice(0, 10);
}

function average(values) {
  if (!values || values.length === 0) {
    return 0;
  }
  return values.reduce((sum, value) => sum + value, 0) / values.length;
}

function createRecordsService({ recordsRepository }) {
  async function getOverview({ userId, days }) {
    const safeDays = clampInteger(days, 1, 365, 30);

    const diagnosisRecords = await recordsRepository.listDiagnosisRecordsByUser(userId, {
      days: safeDays,
      limit: 300,
    });
    const selfRecords = await recordsRepository.listSelfRecordsByUser(userId, {
      days: safeDays,
      limit: 300,
    });

    const trendMap = new Map();

    for (const record of diagnosisRecords) {
      const key = toDayKey(record.created_at_ms);
      if (!trendMap.has(key)) {
        trendMap.set(key, { diagnosis: [], self: [] });
      }
      trendMap.get(key).diagnosis.push(Number(record.avg_score));
    }

    for (const record of selfRecords) {
      const key = toDayKey(record.created_at_ms);
      if (!trendMap.has(key)) {
        trendMap.set(key, { diagnosis: [], self: [] });
      }
      // 8 항목 × 0..3 = 24 max (FaCE Scale 자가보고). 점수가 낮을수록 양호하므로 반전.
      const normalized = Math.max(0, Math.min(1, 1 - Number(record.total_score) / 24));
      trendMap.get(key).self.push(normalized);
    }

    const trends = [...trendMap.entries()]
      .sort((a, b) => a[0].localeCompare(b[0]))
      .map(([date, value]) => ({
        date,
        diagnosis_score: average(value.diagnosis),
        self_care_score: average(value.self),
      }));

    return {
      statusCode: 200,
      body: {
        days: safeDays,
        diagnosis_records: diagnosisRecords,
        self_records: selfRecords,
        trends,
      },
    };
  }

  return {
    getOverview,
  };
}

module.exports = { createRecordsService };
