const { AppError } = require('../../shared/errors/AppError');

// 안면마비 이진 선별(Normal vs Patient) 서비스.
// 입력: 정면 얼굴 사진 1장(base64). 출력: P(Patient)/P(Normal) + 보조 선별 권고.
//
// 모델(EfficientNet-B0, ONNX)이 배포되지 않았거나 네이티브 의존성이 없으면
// available=false 로 폴백합니다. SCREENING_FALLBACK_STUB=on 인 경우에 한해
// UI 점검용 더미 결과(is_stub=true)를 반환합니다(의학적 의미 없음).

const DISCLAIMER =
  '본 결과는 단일 사진 기반 보조 선별 정보이며 의학적 진단이 아닙니다. ' +
  '조명·배경·각도·화질에 따라 정확도가 달라질 수 있으므로, 증상이 있으면 반드시 의료진의 평가를 받으세요.';

function decodeImage(payload) {
  const raw = payload && (payload.image || payload.image_base64 || payload.imageBase64);
  if (typeof raw !== 'string' || raw.length === 0) {
    throw new AppError(400, 'image (base64) is required');
  }

  const commaIndex = raw.indexOf(',');
  const base64 = raw.startsWith('data:') && commaIndex !== -1 ? raw.slice(commaIndex + 1) : raw;

  const buffer = Buffer.from(base64, 'base64');
  if (!buffer || buffer.length < 100) {
    throw new AppError(400, 'invalid or too small image payload');
  }
  return buffer;
}

// 데모/UI 점검 전용 결정적 더미 결과. 의학적 의미 없음.
function stubScores(buffer) {
  let hash = 0;
  const step = Math.max(1, Math.floor(buffer.length / 4096));
  for (let i = 0; i < buffer.length; i += step) {
    hash = (hash * 31 + buffer[i]) >>> 0;
  }
  const probPatient = (hash % 1000) / 1000;
  return { probNormal: 1 - probPatient, probPatient };
}

function createScreeningService({ screeningModel, screeningRepository, config = {} }) {
  const threshold = Number.isFinite(config.threshold) ? config.threshold : 0.5;
  const modelVersion = config.modelVersion || 'efficientnet_b0_binary_v2_robust';
  const stubEnabled = Boolean(config.stubEnabled);

  function buildResult({ probNormal, probPatient, isStub }) {
    const label = probPatient >= threshold ? 'patient' : 'normal';
    const confidence = label === 'patient' ? probPatient : probNormal;
    const labelKo = label === 'patient' ? '안면마비 의심 소견' : '정상 소견';
    const advice =
      label === 'patient'
        ? '안면마비를 시사하는 패턴이 감지되었습니다. 이비인후과/신경과 전문의 평가를 권합니다.'
        : '현재 사진에서 뚜렷한 안면마비 패턴은 감지되지 않았습니다. 증상이 지속되면 진료를 받으세요.';

    return {
      available: true,
      is_stub: Boolean(isStub),
      model_version: modelVersion,
      threshold,
      label,
      label_ko: labelKo,
      prob_patient: Number(probPatient.toFixed(4)),
      prob_normal: Number(probNormal.toFixed(4)),
      confidence: Number(confidence.toFixed(4)),
      advice,
      disclaimer: DISCLAIMER,
    };
  }

  async function unavailableBody() {
    const missing = screeningModel.missingReason();
    return {
      available: false,
      is_stub: false,
      model_version: modelVersion,
      label: null,
      message:
        '선별 모델이 아직 배포되지 않았습니다. ' +
        'best_model_binary.pth 를 ONNX 로 변환해 배치하고 onnxruntime-node/sharp 를 설치하면 활성화됩니다.',
      missing,
      dependencies: screeningModel.dependencyStatus(),
      disclaimer: DISCLAIMER,
    };
  }

  // 분류만 수행(저장 X). { available, isStub, probNormal, probPatient } 또는 { available:false }
  async function classify(payload) {
    const buffer = decodeImage(payload);

    if (await screeningModel.isAvailable()) {
      const scores = await screeningModel.predict(buffer);
      if (scores) {
        return { available: true, isStub: false, ...scores };
      }
    }

    if (stubEnabled) {
      return { available: true, isStub: true, ...stubScores(buffer) };
    }

    return { available: false };
  }

  async function analyze({ payload }) {
    const outcome = await classify(payload || {});
    if (!outcome.available) {
      return { statusCode: 200, body: await unavailableBody() };
    }
    return { statusCode: 200, body: buildResult(outcome) };
  }

  async function intake({ userId, payload }) {
    const outcome = await classify(payload || {});
    if (!outcome.available) {
      return { statusCode: 200, body: await unavailableBody() };
    }

    const result = buildResult(outcome);
    const notes = typeof payload.notes === 'string' ? payload.notes : null;
    const created = await screeningRepository.create({
      userId,
      label: result.label,
      probPatient: result.prob_patient,
      probNormal: result.prob_normal,
      confidence: result.confidence,
      threshold: result.threshold,
      modelVersion: result.model_version,
      isStub: result.is_stub,
      notes,
    });

    return {
      statusCode: 201,
      body: {
        ...result,
        id: created.id,
        created_at_ms: Date.parse(created.created_at) || Date.now(),
        notes,
      },
    };
  }

  async function listHistory({ userId, limit }) {
    const safeLimit = Math.min(Math.max(parseInt(limit, 10) || 30, 1), 200);
    const rows = await screeningRepository.listByUser(userId, { limit: safeLimit });
    return {
      statusCode: 200,
      body: {
        results: rows.map(serialize),
      },
    };
  }

  async function status() {
    const available = await screeningModel.isAvailable();
    return {
      statusCode: 200,
      body: {
        available,
        is_stub: !available && stubEnabled,
        stub_enabled: stubEnabled,
        model_version: modelVersion,
        threshold,
        dependencies: screeningModel.dependencyStatus(),
        missing: available ? [] : screeningModel.missingReason(),
        last_error: screeningModel.getLastError(),
        disclaimer: DISCLAIMER,
      },
    };
  }

  return {
    analyze,
    intake,
    listHistory,
    status,
  };
}

function serialize(row) {
  return {
    id: row.id,
    created_at_ms: Date.parse(row.created_at) || Date.now(),
    label: row.label,
    label_ko: row.label === 'patient' ? '안면마비 의심 소견' : '정상 소견',
    prob_patient: row.prob_patient,
    prob_normal: row.prob_normal,
    confidence: row.confidence,
    threshold: row.threshold,
    model_version: row.model_version,
    is_stub: !!row.is_stub,
    notes: row.notes,
  };
}

module.exports = { createScreeningService };
