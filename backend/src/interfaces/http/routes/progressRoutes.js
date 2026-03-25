const express = require('express');

const { asyncHandler } = require('../../../shared/http/asyncHandler');

function createProgressRoutes({ progressController }) {
  const router = express.Router();
  router.get('/', asyncHandler(progressController.getProgress));
  return router;
}

module.exports = { createProgressRoutes };
