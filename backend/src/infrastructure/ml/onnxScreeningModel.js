const fs = require('fs');

// 안면마비 이진 선별 모델(EfficientNet-B0) 추론 어댑터.
//
// 실행에는 두 개의 네이티브 의존성이 필요하며, 둘 다 optional 입니다.
//   - onnxruntime-node : ONNX 추론 런타임
//   - sharp            : 이미지 디코드/리사이즈
// 의존성 또는 모델 파일(.onnx)이 없으면 available=false 로 동작하고,
// 서비스 레이어가 "모델 미배포" 응답으로 폴백합니다.
//
// 전처리는 노트북(FFHQ_YFP.ipynb)의 eval_transform 과 정확히 일치시킵니다.
//   Resize((224, 224))  -> 종횡비 무시 squash (sharp fit: 'fill')
//   ToTensor()          -> [0, 1]
//   Normalize(mean, std) with ImageNet statistics
//   레이아웃: NCHW float32, 채널 순서 RGB

const IMAGENET_MEAN = [0.485, 0.456, 0.406];
const IMAGENET_STD = [0.229, 0.224, 0.225];
const INPUT_SIZE = 224;

function optionalRequire(moduleName) {
  try {
    // eslint-disable-next-line global-require, import/no-dynamic-require
    return require(moduleName);
  } catch (_) {
    return null;
  }
}

function softmax(logits) {
  const max = Math.max(...logits);
  const exps = logits.map((value) => Math.exp(value - max));
  const sum = exps.reduce((acc, value) => acc + value, 0) || 1;
  return exps.map((value) => value / sum);
}

function createScreeningModel({ modelPath, inputName }) {
  const ort = optionalRequire('onnxruntime-node');
  const sharp = optionalRequire('sharp');

  let session = null;
  let sessionPromise = null;
  let lastError = null;

  function dependencyStatus() {
    return {
      onnxruntime: Boolean(ort),
      sharp: Boolean(sharp),
      modelFile: Boolean(modelPath) && fs.existsSync(modelPath),
    };
  }

  function missingReason() {
    const status = dependencyStatus();
    const missing = [];
    if (!status.onnxruntime) missing.push('onnxruntime-node');
    if (!status.sharp) missing.push('sharp');
    if (!status.modelFile) missing.push(`model file (${modelPath || 'SCREENING_MODEL_PATH 미설정'})`);
    return missing;
  }

  async function ensureSession() {
    if (session) {
      return session;
    }
    if (!ort || !modelPath || !fs.existsSync(modelPath)) {
      return null;
    }
    if (!sessionPromise) {
      sessionPromise = ort
        .InferenceSession.create(modelPath)
        .then((created) => {
          session = created;
          lastError = null;
          return created;
        })
        .catch((error) => {
          lastError = error;
          sessionPromise = null;
          return null;
        });
    }
    return sessionPromise;
  }

  async function isAvailable() {
    if (!ort || !sharp || !modelPath || !fs.existsSync(modelPath)) {
      return false;
    }
    const ready = await ensureSession();
    return Boolean(ready);
  }

  // 이미지 버퍼 -> NCHW float32 Float32Array
  async function preprocess(imageBuffer) {
    const { data, info } = await sharp(imageBuffer)
      .rotate() // EXIF 방향 보정 (휴대폰 사진이 옆으로 들어가는 것 방지)
      .removeAlpha()
      .resize(INPUT_SIZE, INPUT_SIZE, { fit: 'fill' })
      .raw()
      .toBuffer({ resolveWithObject: true });

    const channels = info.channels; // removeAlpha 이후 3 기대
    const pixelCount = INPUT_SIZE * INPUT_SIZE;
    const tensor = new Float32Array(3 * pixelCount);

    for (let i = 0; i < pixelCount; i += 1) {
      for (let c = 0; c < 3; c += 1) {
        const value = data[i * channels + c] / 255;
        // NCHW: 채널 c 의 평면에 픽셀 i 를 배치
        tensor[c * pixelCount + i] = (value - IMAGENET_MEAN[c]) / IMAGENET_STD[c];
      }
    }

    return tensor;
  }

  // 반환: { probNormal, probPatient, logits } 또는 null(미가용)
  async function predict(imageBuffer) {
    const ready = await ensureSession();
    if (!ready || !sharp) {
      return null;
    }

    const tensorData = await preprocess(imageBuffer);
    const feeds = {};
    const resolvedInputName = inputName || ready.inputNames[0];
    feeds[resolvedInputName] = new ort.Tensor('float32', tensorData, [1, 3, INPUT_SIZE, INPUT_SIZE]);

    const results = await ready.run(feeds);
    const outputName = ready.outputNames[0];
    const output = results[outputName];
    const logits = Array.from(output.data).slice(0, 2).map(Number);

    if (logits.length < 2) {
      throw new Error('Unexpected screening model output shape');
    }

    const [probNormal, probPatient] = softmax(logits);
    return { probNormal, probPatient, logits };
  }

  return {
    isAvailable,
    predict,
    dependencyStatus,
    missingReason,
    getLastError: () => (lastError ? lastError.message : null),
  };
}

module.exports = { createScreeningModel, INPUT_SIZE, IMAGENET_MEAN, IMAGENET_STD };
