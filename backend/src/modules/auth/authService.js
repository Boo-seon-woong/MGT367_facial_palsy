const { AppError } = require('../../shared/errors/AppError');
const { isValidEmail } = require('../../shared/utils/validators');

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

function createAuthService({
  env,
  userRepository,
  verificationCodeRepository,
  passwordHasher,
  tokenProvider,
  verificationCodeFactory,
  verificationNotifier,
}) {
  async function issueVerificationCode(user) {
    const code = verificationCodeFactory.generate();
    const codeHash = verificationCodeFactory.hash(code);
    const expiresAt = new Date(Date.now() + env.verificationCodeExpiresMin * 60 * 1000);

    await verificationCodeRepository.create({
      userId: user.id,
      codeHash,
      expiresAt,
    });

    return verificationNotifier.sendVerificationCode({
      to: user.email,
      code,
      expiresMinutes: env.verificationCodeExpiresMin,
    });
  }

  async function register({ email, password, displayName }) {
    if (!isValidEmail(email) || typeof password !== 'string' || password.length < 8) {
      throw new AppError(400, 'Invalid email or password');
    }

    const existing = await userRepository.findByEmail(email);
    if (existing && existing.email_verified) {
      throw new AppError(409, 'Email already registered');
    }

    if (existing && !existing.email_verified) {
      const delivery = await issueVerificationCode(existing);
      return {
        statusCode: 202,
        body: {
          requires_verification: true,
          verification_delivery: delivery.channel,
          user: sanitizeUser(existing),
        },
      };
    }

    const passwordHash = await passwordHasher.hash(password);
    const created = await userRepository.create({
      email,
      passwordHash,
      displayName,
      emailVerified: false,
    });
    const delivery = await issueVerificationCode(created);

    return {
      statusCode: 201,
      body: {
        requires_verification: true,
        verification_delivery: delivery.channel,
        user: sanitizeUser(created),
      },
    };
  }

  async function login({ email, password }) {
    if (!isValidEmail(email) || typeof password !== 'string') {
      throw new AppError(400, 'Invalid email or password');
    }

    const user = await userRepository.findByEmail(email);
    if (!user) {
      throw new AppError(401, 'Invalid credentials');
    }

    const matched = await passwordHasher.compare(password, user.password_hash);
    if (!matched) {
      throw new AppError(401, 'Invalid credentials');
    }

    if (!user.email_verified) {
      return {
        statusCode: 200,
        body: {
          error: 'Email verification required',
          requires_verification: true,
          user: sanitizeUser(user),
        },
      };
    }

    const token = tokenProvider.sign({ userId: user.id, email: user.email });
    return {
      statusCode: 200,
      body: {
        user: sanitizeUser(user),
        token,
      },
    };
  }

  async function verifyEmail({ email, code }) {
    if (!isValidEmail(email) || typeof code !== 'string' || code.length < 4) {
      throw new AppError(400, 'Invalid email or code');
    }

    const user = await userRepository.findByEmail(email);
    if (!user) {
      throw new AppError(404, 'User not found');
    }

    if (user.email_verified) {
      const token = tokenProvider.sign({ userId: user.id, email: user.email });
      return {
        statusCode: 200,
        body: {
          user: sanitizeUser(user),
          token,
        },
      };
    }

    const activeCode = await verificationCodeRepository.findLatestActiveByUser(user.id);
    if (!activeCode) {
      throw new AppError(400, 'Verification code expired. Request a new code.');
    }

    const incomingHash = verificationCodeFactory.hash(code);
    if (incomingHash !== activeCode.code_hash) {
      throw new AppError(400, 'Invalid verification code');
    }

    await verificationCodeRepository.consume(activeCode.id);
    const verified = await userRepository.markVerified(user.id);
    const token = tokenProvider.sign({ userId: user.id, email: user.email });

    return {
      statusCode: 200,
      body: {
        user: sanitizeUser(verified || { ...user, email_verified: true }),
        token,
      },
    };
  }

  async function resendVerification({ email }) {
    if (!isValidEmail(email)) {
      throw new AppError(400, 'Invalid email');
    }

    const user = await userRepository.findByEmail(email);
    if (!user) {
      throw new AppError(404, 'User not found');
    }

    if (user.email_verified) {
      throw new AppError(400, 'Email already verified');
    }

    const delivery = await issueVerificationCode(user);
    return {
      statusCode: 200,
      body: {
        message: 'Verification code resent',
        verification_delivery: delivery.channel,
      },
    };
  }

  async function me(userId) {
    const user = await userRepository.findById(userId);
    if (!user) {
      throw new AppError(404, 'User not found');
    }

    return {
      statusCode: 200,
      body: {
        user: sanitizeUser(user),
      },
    };
  }

  return {
    register,
    login,
    verifyEmail,
    resendVerification,
    me,
  };
}

module.exports = { createAuthService };
