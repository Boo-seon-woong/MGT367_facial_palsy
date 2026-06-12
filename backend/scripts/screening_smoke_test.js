#!/usr/bin/env node
/*
 * End-to-end screening smoke test through the REAL serving adapter.
 *
 * Loads the deployed ONNX via the same onnxScreeningModel.js the API uses,
 * runs the exact serving preprocessing (sharp squash 224 + ImageNet norm) on
 * held-out test images, and reports Normal specificity / false-positive rate and
 * Patient sensitivity. This is the proof that normal faces are no longer flagged
 * as facial-palsy suspects.
 *
 * Usage: node scripts/screening_smoke_test.js [manifest.json] [model.onnx]
 */
const fs = require('fs');
const path = require('path');
const { createScreeningModel } = require('../src/infrastructure/ml/onnxScreeningModel');

async function main() {
  const manifestPath = process.argv[2]
    || path.join(__dirname, '_smoke', 'manifest.json');
  const modelPath = process.argv[3]
    || path.join(__dirname, '..', 'ml', 'models', 'screening_efficientnet_b0.onnx');

  if (!fs.existsSync(manifestPath)) {
    console.error(`[error] smoke manifest not found: ${manifestPath}`);
    process.exit(2);
  }
  const samples = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
  const model = createScreeningModel({ modelPath, inputName: '' });

  if (!(await model.isAvailable())) {
    console.error('[error] screening model unavailable:', model.missingReason(),
      '| last error:', model.getLastError());
    process.exit(2);
  }
  console.log(`model: ${modelPath}`);
  console.log(`samples: ${samples.length}`);

  const stats = {
    normal: { total: 0, correct: 0, probSum: 0 },
    patient: { total: 0, correct: 0, probSum: 0 },
  };
  const threshold = 0.5;

  for (const s of samples) {
    let buffer;
    try {
      buffer = fs.readFileSync(s.path);
    } catch (_) {
      continue;
    }
    const scores = await model.predict(buffer);
    if (!scores) continue;
    const predPatient = scores.probPatient >= threshold;
    const key = s.label === 'patient' ? 'patient' : 'normal';
    stats[key].total += 1;
    stats[key].probSum += scores.probPatient;
    const correct = (key === 'patient') === predPatient;
    if (correct) stats[key].correct += 1;
  }

  const specificity = stats.normal.total ? stats.normal.correct / stats.normal.total : NaN;
  const sensitivity = stats.patient.total ? stats.patient.correct / stats.patient.total : NaN;
  const fpRate = 1 - specificity;

  console.log('\n===== BACKEND SERVING SMOKE TEST =====');
  console.log(`Normal  (n=${stats.normal.total}) : specificity=${(specificity * 100).toFixed(1)}% `
    + `| FALSE-POSITIVE rate=${(fpRate * 100).toFixed(1)}% `
    + `| mean P(patient)=${(stats.normal.probSum / (stats.normal.total || 1)).toFixed(3)}`);
  console.log(`Patient (n=${stats.patient.total}) : sensitivity=${(sensitivity * 100).toFixed(1)}% `
    + `| mean P(patient)=${(stats.patient.probSum / (stats.patient.total || 1)).toFixed(3)}`);

  // Success: normal faces are mostly classified normal (false-positive bug fixed).
  const PASS_SPECIFICITY = 0.70;
  if (!(specificity >= PASS_SPECIFICITY)) {
    console.error(`\n[FAIL] Normal specificity ${(specificity * 100).toFixed(1)}% < `
      + `${(PASS_SPECIFICITY * 100).toFixed(0)}% target — normal faces still over-flagged.`);
    process.exit(1);
  }
  console.log(`\n[PASS] Normal specificity ${(specificity * 100).toFixed(1)}% >= `
    + `${(PASS_SPECIFICITY * 100).toFixed(0)}% — false-positive behaviour fixed.`);
}

main().catch((err) => {
  console.error('[error]', err);
  process.exit(2);
});
