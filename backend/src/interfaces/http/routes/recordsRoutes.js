const express = require('express');

const { asyncHandler } = require('../../../shared/http/asyncHandler');

function createRecordsRoutes({ recordsController }) {
  const router = express.Router();
  router.get('/overview', asyncHandler(recordsController.getOverview));
  return router;
}

module.exports = { createRecordsRoutes };
