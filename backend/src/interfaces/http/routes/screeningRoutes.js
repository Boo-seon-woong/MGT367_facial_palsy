const express = require('express');

const { asyncHandler } = require('../../../shared/http/asyncHandler');

function createScreeningRoutes({ screeningController, authMiddleware }) {
  const router = express.Router();

  // 미인증 사용자도 선별 결과를 미리 확인할 수 있도록 analyze/status 는 공개(저장 X).
  router.get('/status', asyncHandler(screeningController.status));
  router.post('/analyze', asyncHandler(screeningController.analyze));

  router.use(authMiddleware);
  router.post('/intake', asyncHandler(screeningController.submitIntake));
  router.get('/history', asyncHandler(screeningController.listHistory));

  return router;
}

module.exports = { createScreeningRoutes };
