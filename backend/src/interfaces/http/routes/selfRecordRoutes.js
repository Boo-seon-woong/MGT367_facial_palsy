const express = require('express');

const { asyncHandler } = require('../../../shared/http/asyncHandler');

function createSelfRecordRoutes({ selfRecordController }) {
  const router = express.Router();

  router.get('/checklist', asyncHandler(selfRecordController.getChecklist));
  router.get('/', asyncHandler(selfRecordController.listHistory));
  router.post('/', asyncHandler(selfRecordController.submitRecord));

  return router;
}

module.exports = { createSelfRecordRoutes };
