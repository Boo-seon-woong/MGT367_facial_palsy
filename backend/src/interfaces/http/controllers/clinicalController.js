function createClinicalController({ clinicalScoringService, clinicalCatalog }) {
  return {
    getProtocol(_req, res) {
      res.status(200).json({
        protocol: clinicalCatalog.listProtocol(),
        resting_items: clinicalCatalog.listRestingItems(),
        voluntary_expressions: clinicalCatalog.listVoluntaryExpressions(),
        hb_grades: clinicalCatalog.listHouseBrackmannGrades(),
        red_flags: clinicalCatalog.listRedFlags(),
      });
    },

    async submitAssessment(req, res) {
      const result = await clinicalScoringService.submitAssessment({
        userId: req.user.id,
        payload: req.body,
      });
      res.status(result.statusCode).json(result.body);
    },

    async listHistory(req, res) {
      const result = await clinicalScoringService.listHistory({
        userId: req.user.id,
        limit: req.query.limit,
      });
      res.status(result.statusCode).json(result.body);
    },

    async getLatest(req, res) {
      const result = await clinicalScoringService.getLatest({ userId: req.user.id });
      res.status(result.statusCode).json(result.body);
    },
  };
}

module.exports = { createClinicalController };
