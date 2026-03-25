function createRecordsController({ recordsService }) {
  return {
    async getOverview(req, res) {
      const result = await recordsService.getOverview({
        userId: req.user.id,
        days: req.query.days,
      });
      res.status(result.statusCode).json(result.body);
    },
  };
}

module.exports = { createRecordsController };
