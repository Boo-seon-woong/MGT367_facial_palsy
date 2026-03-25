function createSelfRecordController({ selfRecordService }) {
  return {
    getChecklist(_req, res) {
      const result = selfRecordService.getChecklist();
      res.status(result.statusCode).json(result.body);
    },

    async submitRecord(req, res) {
      const result = await selfRecordService.submitRecord({
        userId: req.user.id,
        payload: req.body,
      });
      res.status(result.statusCode).json(result.body);
    },

    async listHistory(req, res) {
      const result = await selfRecordService.listHistory({
        userId: req.user.id,
        limit: req.query.limit,
      });
      res.status(result.statusCode).json(result.body);
    },
  };
}

module.exports = { createSelfRecordController };
