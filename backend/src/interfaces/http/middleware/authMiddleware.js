function createAuthMiddleware({ tokenProvider }) {
  return function authMiddleware(req, res, next) {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'Missing bearer token' });
    }

    const token = authHeader.slice('Bearer '.length);

    try {
      const payload = tokenProvider.verify(token);
      req.user = { id: payload.userId, email: payload.email };
      return next();
    } catch (_) {
      return res.status(401).json({ error: 'Invalid token' });
    }
  };
}

module.exports = { createAuthMiddleware };
