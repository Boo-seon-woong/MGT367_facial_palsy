function createProgressController({ progressService }) {
  return {
    async getProgress(req, res) {
      const result = await progressService.getProgress({
        userId: req.user.id,
        days: req.query.days,
      });
      res.status(result.statusCode).json(result.body);
    },
  };
}

module.exports = { createProgressController };
