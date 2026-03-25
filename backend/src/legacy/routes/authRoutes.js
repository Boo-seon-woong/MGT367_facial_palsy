const express = require('express');

const {
  login,
  me,
  register,
  resendVerification,
  verifyEmail,
} = require('../controllers/authController');
const { authMiddleware } = require('../middleware/auth');

const router = express.Router();

router.post('/register', register);
router.post('/login', login);
router.post('/verify-email', verifyEmail);
router.post('/resend-verification', resendVerification);
router.get('/me', authMiddleware, me);

module.exports = { authRoutes: router };
