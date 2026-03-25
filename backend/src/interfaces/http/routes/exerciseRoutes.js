const express = require('express');

function createExerciseRoutes({ exerciseController }) {
  const router = express.Router();
  router.get('/list', exerciseController.getList);
  return router;
}

module.exports = { createExerciseRoutes };
