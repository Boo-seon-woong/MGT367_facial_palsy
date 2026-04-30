function createTriageController({ triageService }) {
  return {
    async submitIntake(req, res) {
      const result = await triageService.submitIntake({
        userId: req.user.id,
        payload: req.body,
      });
      res.status(result.statusCode).json(result.body);
    },

    previewIntake(req, res) {
      const result = triageService.previewIntake({ payload: req.body });
      res.status(result.statusCode).json(result.body);
    },

    async listHistory(req, res) {
      const result = await triageService.listHistory({
        userId: req.user.id,
        limit: req.query.limit,
      });
      res.status(result.statusCode).json(result.body);
    },
  };
}

module.exports = { createTriageController };
