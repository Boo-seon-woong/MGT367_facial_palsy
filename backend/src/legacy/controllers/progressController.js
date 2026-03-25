const { fetchProgress } = require('../models/progressModel');

async function getProgress(req, res) {
  const days = Number(req.query.days || 30);
  const safeDays = Number.isFinite(days) && days > 0 ? Math.min(days, 365) : 30;

  const rows = await fetchProgress({ userId: req.user.id, days: safeDays });

  return res.json({
    user_id: req.user.id,
    days: safeDays,
    summaries: rows,
  });
}

module.exports = { getProgress };
