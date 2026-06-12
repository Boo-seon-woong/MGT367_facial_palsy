const express = require('express');

const { asyncHandler } = require('../../../shared/http/asyncHandler');

function createClinicalRoutes({ clinicalController, authMiddleware }) {
  const router = express.Router();

  // 프로토콜/카탈로그는 인증 없이 모바일에서 가져갈 수 있음.
  router.get('/protocol', asyncHandler(clinicalController.getProtocol));

  router.use(authMiddleware);
  router.post('/assessment', asyncHandler(clinicalController.submitAssessment));
  router.get('/assessment/latest', asyncHandler(clinicalController.getLatest));
  router.get('/assessment', asyncHandler(clinicalController.listHistory));

  return router;
}

module.exports = { createClinicalRoutes };
