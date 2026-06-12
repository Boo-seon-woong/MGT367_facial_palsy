const path = require('path');
const dotenv = require('dotenv');

dotenv.config();

const env = {
  host: process.env.HOST || '0.0.0.0',
  port: Number(process.env.PORT || 3000),
  jwtSecret: process.env.JWT_SECRET || 'dev-secret',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',
  verificationCodeExpiresMin: Number(process.env.VERIFICATION_CODE_EXPIRES_MIN || 10),
  smtpHost: process.env.SMTP_HOST || '',
  smtpPort: Number(process.env.SMTP_PORT || 587),
  smtpSecure: process.env.SMTP_SECURE === 'true',
  smtpUser: process.env.SMTP_USER || '',
  smtpPass: process.env.SMTP_PASS || '',
  smtpFrom: process.env.SMTP_FROM || 'no-reply@face-rehab.local',
  databasePath:
    process.env.DATABASE_PATH ||
    path.join(__dirname, '..', '..', 'data', 'face_rehab.sqlite3'),
  // 요청 바디 한도(선별 검사 base64 이미지 수용을 위해 기본값을 키움).
  jsonBodyLimit: process.env.JSON_BODY_LIMIT || '6mb',
  // 안면마비 이진 선별 모델(EfficientNet-B0, ONNX).
  screening: {
    modelPath:
      process.env.SCREENING_MODEL_PATH ||
      path.join(__dirname, '..', '..', 'ml', 'models', 'screening_efficientnet_b0.onnx'),
    inputName: process.env.SCREENING_MODEL_INPUT || '',
    modelVersion: process.env.SCREENING_MODEL_VERSION || 'efficientnet_b0_binary_v2_robust',
    threshold: Number(process.env.SCREENING_THRESHOLD || 0.5),
    stubEnabled: ['on', 'true', '1'].includes(
      String(process.env.SCREENING_FALLBACK_STUB || '').toLowerCase(),
    ),
  },
};

module.exports = { env };
