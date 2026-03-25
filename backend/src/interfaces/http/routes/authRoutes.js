const express = require('express');

const { asyncHandler } = require('../../../shared/http/asyncHandler');

function createAuthRoutes({ authController, authMiddleware }) {
  const router = express.Router();

  router.post('/register', asyncHandler(authController.register));
  router.post('/login', asyncHandler(authController.login));
  router.post('/verify-email', asyncHandler(authController.verifyEmail));
  router.post('/resend-verification', asyncHandler(authController.resendVerification));
  router.get('/me', authMiddleware, asyncHandler(authController.me));

  return router;
}

module.exports = { createAuthRoutes };
