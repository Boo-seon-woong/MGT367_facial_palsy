const express = require('express');

const { getRecordsOverview } = require('../controllers/recordsController');

const router = express.Router();

router.get('/overview', getRecordsOverview);

module.exports = { recordsRoutes: router };
