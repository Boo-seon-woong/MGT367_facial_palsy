const express = require('express');

const { asyncHandler } = require('../../../shared/http/asyncHandler');

function createTriageRoutes({ triageController, authMiddleware }) {
  const router = express.Router();

  // 미인증 사용자도 자가 트리아지 결과를 미리 확인할 수 있도록 preview는 공개.
  router.post('/preview', asyncHandler(triageController.previewIntake));

  router.use(authMiddleware);
  router.post('/intake', asyncHandler(triageController.submitIntake));
  router.get('/intake', asyncHandler(triageController.listHistory));

  return router;
}

module.exports = { createTriageRoutes };
