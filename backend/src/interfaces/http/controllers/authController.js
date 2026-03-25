function createAuthController({ authService }) {
  return {
    async register(req, res) {
      const result = await authService.register({
        email: req.body && req.body.email,
        password: req.body && req.body.password,
        displayName: req.body && req.body.display_name,
      });
      res.status(result.statusCode).json(result.body);
    },

    async login(req, res) {
      const result = await authService.login({
        email: req.body && req.body.email,
        password: req.body && req.body.password,
      });
      res.status(result.statusCode).json(result.body);
    },

    async verifyEmail(req, res) {
      const result = await authService.verifyEmail({
        email: req.body && req.body.email,
        code: req.body && req.body.code,
      });
      res.status(result.statusCode).json(result.body);
    },

    async resendVerification(req, res) {
      const result = await authService.resendVerification({
        email: req.body && req.body.email,
      });
      res.status(result.statusCode).json(result.body);
    },

    async me(req, res) {
      const result = await authService.me(req.user.id);
      res.status(result.statusCode).json(result.body);
    },
  };
}

module.exports = { createAuthController };
