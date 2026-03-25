const express = require('express');

const {
  startSession,
  submitResult,
} = require('../controllers/sessionController');

const router = express.Router();

router.post('/start', startSession);
router.post('/result', submitResult);

module.exports = { sessionRoutes: router };
