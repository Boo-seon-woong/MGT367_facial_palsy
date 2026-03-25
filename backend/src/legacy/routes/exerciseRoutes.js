const express = require('express');

const { getExerciseList } = require('../controllers/exerciseController');

const router = express.Router();

router.get('/list', getExerciseList);

module.exports = { exerciseRoutes: router };
