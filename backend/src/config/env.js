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
};

module.exports = { env };
