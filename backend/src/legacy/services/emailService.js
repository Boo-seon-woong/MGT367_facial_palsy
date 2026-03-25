const { env } = require('../config/env');

let nodemailer = null;
try {
  // Optional at runtime until dependencies are installed.
  nodemailer = require('nodemailer');
} catch (_) {
  nodemailer = null;
}

function hasSmtpConfig() {
  return Boolean(env.smtpHost && env.smtpUser && env.smtpPass);
}

function createTransporter() {
  if (!hasSmtpConfig() || !nodemailer) {
    return null;
  }

  return nodemailer.createTransport({
    host: env.smtpHost,
    port: env.smtpPort,
    secure: env.smtpSecure,
    auth: {
      user: env.smtpUser,
      pass: env.smtpPass,
    },
  });
}

async function sendVerificationCode({ to, code }) {
  const transporter = createTransporter();

  if (!transporter) {
    console.log(
      `[email-fallback] verification code for ${to}: ${code} (set SMTP_* in .env to send real emails)`,
    );
    return { delivered: false, channel: 'console' };
  }

  await transporter.sendMail({
    from: env.smtpFrom,
    to,
    subject: 'Facial Palsy Recovery Studio Email Verification',
    text: `Your verification code is ${code}. This code expires in ${env.verificationCodeExpiresMin} minutes.`,
  });

  return { delivered: true, channel: 'smtp' };
}

module.exports = {
  sendVerificationCode,
};
