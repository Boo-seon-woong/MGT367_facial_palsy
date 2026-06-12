function createScreeningController({ screeningService }) {
  return {
    async analyze(req, res) {
      const result = await screeningService.analyze({ payload: req.body });
      res.status(result.statusCode).json(result.body);
    },

    async submitIntake(req, res) {
      const result = await screeningService.intake({
        userId: req.user.id,
        payload: req.body,
      });
      res.status(result.statusCode).json(result.body);
    },

    async listHistory(req, res) {
      const result = await screeningService.listHistory({
        userId: req.user.id,
        limit: req.query.limit,
      });
      res.status(result.statusCode).json(result.body);
    },

    async status(_req, res) {
      const result = await screeningService.status();
      res.status(result.statusCode).json(result.body);
    },
  };
}

module.exports = { createScreeningController };
