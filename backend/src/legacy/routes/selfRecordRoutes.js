const express = require('express');

const {
  getChecklist,
  listSelfRecordHistory,
  submitSelfRecord,
} = require('../controllers/selfRecordController');

const router = express.Router();

router.get('/checklist', getChecklist);
router.get('/', listSelfRecordHistory);
router.post('/', submitSelfRecord);

module.exports = { selfRecordRoutes: router };
