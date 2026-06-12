const express = require('express');

const { asyncHandler } = require('../../../shared/http/asyncHandler');

function createExerciseRoutes({ exerciseController }) {
  const router = express.Router();
  router.get('/list', asyncHandler(exerciseController.getList));
  return router;
}

module.exports = { createExerciseRoutes };
