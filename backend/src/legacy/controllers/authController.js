const { env } = require('../config/env');
const { createVerificationCode, findLatestActiveCodeByUser, consumeCode } = require('../models/verificationCodeModel');
const { createUser, findUserByEmail, findUserById, markUserVerified } = require('../models/userModel');
const { sendVerificationCode } = require('../services/emailService');
const { generateVerificationCode, hashVerificationCode } = require('../services/verificationService');
const { comparePassword, hashPassword } = require('../utils/hash');
const { signToken } = require('../utils/jwt');

function isValidEmail(value) {
  return typeof value === 'string' && value.includes('@') && value.length <= 320;
}

function sanitizeUser(user) {
  return {
    id: user.id,
    email: user.email,
    display_name: user.display_name,
    email_verified: user.email_verified,
    verified_at: user.verified_at,
    created_at: user.created_at,
  };
}

async function issueVerificationCode(user) {
  const code = generateVerificationCode();
  const hash = hashVerificationCode(code);
  const expiresAt = new Date(Date.now() + env.verificationCodeExpiresMin * 60 * 1000);

  await createVerificationCode({ userId: user.id, codeHash: hash, expiresAt });
  const delivery = await sendVerificationCode({ to: user.email, code });
  return delivery;
}

async function register(req, res) {
  const { email, password, display_name: displayName } = req.body || {};

  if (!isValidEmail(email) || typeof password !== 'string' || password.length < 8) {
    return res.status(400).json({ error: 'Invalid email or password' });
  }

  const existing = await findUserByEmail(email);
  if (existing && existing.email_verified) {
    return res.status(409).json({ error: 'Email already registered' });
  }

  if (existing && !existing.email_verified) {
    const delivery = await issueVerificationCode(existing);
    return res.status(202).json({
      requires_verification: true,
      verification_delivery: delivery.channel,
      user: sanitizeUser(existing),
    });
  }

  const passwordHash = await hashPassword(password);
  const user = await createUser({
    email,
    passwordHash,
    displayName,
    emailVerified: false,
  });

  const delivery = await issueVerificationCode(user);

  return res.status(201).json({
    requires_verification: true,
    verification_delivery: delivery.channel,
    user: sanitizeUser(user),
  });
}

async function login(req, res) {
  const { email, password } = req.body || {};

  if (!isValidEmail(email) || typeof password !== 'string') {
    return res.status(400).json({ error: 'Invalid email or password' });
  }

  const user = await findUserByEmail(email);
  if (!user) {
    return res.status(401).json({ error: 'Invalid credentials' });
  }

  const ok = await comparePassword(password, user.password_hash);
  if (!ok) {
    return res.status(401).json({ error: 'Invalid credentials' });
  }

  if (!user.email_verified) {
    return res.status(200).json({
      error: 'Email verification required',
      requires_verification: true,
      user: sanitizeUser(user),
    });
  }

  const token = signToken({ userId: user.id, email: user.email });

  return res.json({
    user: sanitizeUser(user),
    token,
  });
}

async function verifyEmail(req, res) {
  const { email, code } = req.body || {};

  if (!isValidEmail(email) || typeof code !== 'string' || code.length < 4) {
    return res.status(400).json({ error: 'Invalid email or code' });
  }

  const user = await findUserByEmail(email);
  if (!user) {
    return res.status(404).json({ error: 'User not found' });
  }

  if (user.email_verified) {
    const token = signToken({ userId: user.id, email: user.email });
    return res.json({ user: sanitizeUser(user), token });
  }

  const activeCode = await findLatestActiveCodeByUser(user.id);
  if (!activeCode) {
    return res.status(400).json({ error: 'Verification code expired. Request a new code.' });
  }

  const incomingHash = hashVerificationCode(code);
  if (incomingHash !== activeCode.code_hash) {
    return res.status(400).json({ error: 'Invalid verification code' });
  }

  await consumeCode(activeCode.id);
  const verifiedUser = await markUserVerified(user.id);
  const token = signToken({ userId: user.id, email: user.email });

  return res.json({
    user: sanitizeUser(verifiedUser || { ...user, email_verified: true }),
    token,
  });
}

async function resendVerification(req, res) {
  const { email } = req.body || {};

  if (!isValidEmail(email)) {
    return res.status(400).json({ error: 'Invalid email' });
  }

  const user = await findUserByEmail(email);
  if (!user) {
    return res.status(404).json({ error: 'User not found' });
  }

  if (user.email_verified) {
    return res.status(400).json({ error: 'Email already verified' });
  }

  const delivery = await issueVerificationCode(user);
  return res.json({
    message: 'Verification code resent',
    verification_delivery: delivery.channel,
  });
}

async function me(req, res) {
  const currentUser = await findUserById(req.user.id);
  if (!currentUser) {
    return res.status(404).json({ error: 'User not found' });
  }

  return res.json({ user: sanitizeUser(currentUser) });
}

module.exports = {
  register,
  login,
  verifyEmail,
  resendVerification,
  me,
};
