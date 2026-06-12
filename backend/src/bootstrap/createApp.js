const express = require('express');
const cors = require('cors');

const { env } = require('../config/env');
const { AppError } = require('../shared/errors/AppError');
const { createAuthRoutes } = require('../interfaces/http/routes/authRoutes');
const { createSessionRoutes } = require('../interfaces/http/routes/sessionRoutes');
const { createExerciseRoutes } = require('../interfaces/http/routes/exerciseRoutes');
const { createProgressRoutes } = require('../interfaces/http/routes/progressRoutes');
const { createSelfRecordRoutes } = require('../interfaces/http/routes/selfRecordRoutes');
const { createRecordsRoutes } = require('../interfaces/http/routes/recordsRoutes');
const { createClinicalRoutes } = require('../interfaces/http/routes/clinicalRoutes');
const { createTriageRoutes } = require('../interfaces/http/routes/triageRoutes');
const { createScreeningRoutes } = require('../interfaces/http/routes/screeningRoutes');

function createApp({ controllers, authMiddleware }) {
  const app = express();

  app.use(cors());
  app.use(express.json({ limit: env.jsonBodyLimit }));

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok', service: 'face-rehab-server' });
  });

  app.use('/auth', createAuthRoutes({
    authController: controllers.authController,
    authMiddleware,
  }));
  app.use('/exercise', createExerciseRoutes({ exerciseController: controllers.exerciseController }));
  app.use('/session', authMiddleware, createSessionRoutes({ sessionController: controllers.sessionController }));
  app.use('/progress', authMiddleware, createProgressRoutes({ progressController: controllers.progressController }));
  app.use('/self-record', authMiddleware, createSelfRecordRoutes({ selfRecordController: controllers.selfRecordController }));
  app.use('/records', authMiddleware, createRecordsRoutes({ recordsController: controllers.recordsController }));
  app.use(
    '/clinical',
    createClinicalRoutes({
      clinicalController: controllers.clinicalController,
      authMiddleware,
    }),
  );
  app.use(
    '/triage',
    createTriageRoutes({
      triageController: controllers.triageController,
      authMiddleware,
    }),
  );
  app.use(
    '/screening',
    createScreeningRoutes({
      screeningController: controllers.screeningController,
      authMiddleware,
    }),
  );

  app.use((err, _req, res, _next) => {
    if (err instanceof AppError) {
      return res.status(err.statusCode).json({ error: err.message });
    }

    console.error(err);
    return res.status(500).json({ error: 'Internal server error' });
  });

  return app;
}

module.exports = { createApp };
