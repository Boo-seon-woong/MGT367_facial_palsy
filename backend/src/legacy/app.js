const express = require('express');
const cors = require('cors');

const { authMiddleware } = require('./middleware/auth');
const { authRoutes } = require('./routes/authRoutes');
const { exerciseRoutes } = require('./routes/exerciseRoutes');
const { progressRoutes } = require('./routes/progressRoutes');
const { recordsRoutes } = require('./routes/recordsRoutes');
const { selfRecordRoutes } = require('./routes/selfRecordRoutes');
const { sessionRoutes } = require('./routes/sessionRoutes');

const app = express();

app.use(cors());
app.use(express.json({ limit: '1mb' }));

app.get('/health', (_req, res) => {
  res.json({ status: 'ok', service: 'face-rehab-server' });
});

app.use('/auth', authRoutes);
app.use('/exercise', exerciseRoutes);
app.use('/session', authMiddleware, sessionRoutes);
app.use('/progress', authMiddleware, progressRoutes);
app.use('/self-record', authMiddleware, selfRecordRoutes);
app.use('/records', authMiddleware, recordsRoutes);

app.use((err, _req, res, _next) => {
  console.error(err);
  res.status(500).json({ error: 'Internal server error' });
});

module.exports = { app };
