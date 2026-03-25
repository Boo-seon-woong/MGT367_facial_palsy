const { clampInteger } = require('../../shared/utils/validators');

function createProgressService({ progressRepository }) {
  async function getProgress({ userId, days }) {
    const safeDays = clampInteger(days, 1, 365, 30);
    const summaries = await progressRepository.fetchProgress({ userId, days: safeDays });

    return {
      statusCode: 200,
      body: {
        user_id: userId,
        days: safeDays,
        summaries,
      },
    };
  }

  return {
    getProgress,
  };
}

module.exports = { createProgressService };
