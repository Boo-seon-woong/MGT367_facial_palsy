const express = require('express');

const { asyncHandler } = require('../../../shared/http/asyncHandler');

function createSessionRoutes({ sessionController }) {
  const router = express.Router();

  router.post('/start', asyncHandler(sessionController.startSession));
  router.post('/result', asyncHandler(sessionController.submitResult));

  return router;
}

module.exports = { createSessionRoutes };
