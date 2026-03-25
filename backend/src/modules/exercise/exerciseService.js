function createExerciseService({ exerciseCatalog }) {
  function listExercises() {
    return {
      statusCode: 200,
      body: {
        exercises: exerciseCatalog.list(),
      },
    };
  }

  return {
    listExercises,
  };
}

module.exports = { createExerciseService };
