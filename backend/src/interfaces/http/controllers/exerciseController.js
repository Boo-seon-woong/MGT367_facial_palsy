function createExerciseController({ exerciseService }) {
  return {
    getList(_req, res) {
      const result = exerciseService.listExercises();
      res.status(result.statusCode).json(result.body);
    },
  };
}

module.exports = { createExerciseController };
