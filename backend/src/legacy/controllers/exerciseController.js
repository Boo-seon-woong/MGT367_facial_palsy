const { getExerciseCatalog } = require('../services/exerciseService');

function getExerciseList(_req, res) {
  return res.json({ exercises: getExerciseCatalog() });
}

module.exports = { getExerciseList };
