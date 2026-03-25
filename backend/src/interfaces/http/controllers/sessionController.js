function createSessionController({ sessionService }) {
  return {
    async startSession(req, res) {
      const result = await sessionService.startSession({
        userId: req.user.id,
        deviceId: req.body && req.body.device_id,
      });
      res.status(result.statusCode).json(result.body);
    },

    async submitResult(req, res) {
      const result = await sessionService.submitResult({
        userId: req.user.id,
        payload: req.body,
      });
      res.status(result.statusCode).json(result.body);
    },
  };
}

module.exports = { createSessionController };
