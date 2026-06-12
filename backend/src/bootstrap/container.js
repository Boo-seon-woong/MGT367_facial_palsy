const { env } = require('../config/env');

const { SqliteClient } = require('../infrastructure/db/sqliteClient');
const { createUserRepository } = require('../infrastructure/repositories/userRepository');
const { createVerificationCodeRepository } = require('../infrastructure/repositories/verificationCodeRepository');
const { createSessionRepository } = require('../infrastructure/repositories/sessionRepository');
const { createSelfRecordRepository } = require('../infrastructure/repositories/selfRecordRepository');
const { createRecordsRepository } = require('../infrastructure/repositories/recordsRepository');
const { createProgressRepository } = require('../infrastructure/repositories/progressRepository');
const { createClinicalAssessmentRepository } = require('../infrastructure/repositories/clinicalAssessmentRepository');
const { createTriageRepository } = require('../infrastructure/repositories/triageRepository');
const { createScreeningRepository } = require('../infrastructure/repositories/screeningRepository');
const { createScreeningModel } = require('../infrastructure/ml/onnxScreeningModel');
const { createPasswordHasher } = require('../infrastructure/security/passwordHasher');
const { createTokenProvider } = require('../infrastructure/security/tokenProvider');
const { createVerificationCodeFactory } = require('../infrastructure/security/verificationCodeFactory');
const { createVerificationNotifier } = require('../infrastructure/notification/verificationNotifier');
const { createExerciseCatalog } = require('../infrastructure/catalog/exerciseCatalog');
const { createChecklistCatalog } = require('../infrastructure/catalog/checklistCatalog');
const { createClinicalCatalog } = require('../infrastructure/catalog/clinicalCatalog');

const { createAuthService } = require('../modules/auth/authService');
const { createSessionService } = require('../modules/session/sessionService');
const { createExerciseService } = require('../modules/exercise/exerciseService');
const { createProgressService } = require('../modules/progress/progressService');
const { createSelfRecordService } = require('../modules/selfRecord/selfRecordService');
const { createRecordsService } = require('../modules/records/recordsService');
const { createClinicalScoringService } = require('../modules/clinical/clinicalScoringService');
const { createTriageService } = require('../modules/triage/triageService');
const { createScreeningService } = require('../modules/screening/screeningService');

const { createAuthController } = require('../interfaces/http/controllers/authController');
const { createSessionController } = require('../interfaces/http/controllers/sessionController');
const { createExerciseController } = require('../interfaces/http/controllers/exerciseController');
const { createProgressController } = require('../interfaces/http/controllers/progressController');
const { createSelfRecordController } = require('../interfaces/http/controllers/selfRecordController');
const { createRecordsController } = require('../interfaces/http/controllers/recordsController');
const { createClinicalController } = require('../interfaces/http/controllers/clinicalController');
const { createTriageController } = require('../interfaces/http/controllers/triageController');
const { createScreeningController } = require('../interfaces/http/controllers/screeningController');

const { createAuthMiddleware } = require('../interfaces/http/middleware/authMiddleware');

function createContainer() {
  const db = new SqliteClient({ databasePath: env.databasePath });

  const userRepository = createUserRepository({ db });
  const verificationCodeRepository = createVerificationCodeRepository({ db });
  const sessionRepository = createSessionRepository({ db });
  const selfRecordRepository = createSelfRecordRepository({ db });
  const recordsRepository = createRecordsRepository({ db });
  const progressRepository = createProgressRepository({ db });
  const clinicalAssessmentRepository = createClinicalAssessmentRepository({ db });
  const triageRepository = createTriageRepository({ db });
  const screeningRepository = createScreeningRepository({ db });

  const passwordHasher = createPasswordHasher();
  const tokenProvider = createTokenProvider({ secret: env.jwtSecret, expiresIn: env.jwtExpiresIn });
  const verificationCodeFactory = createVerificationCodeFactory();
  const verificationNotifier = createVerificationNotifier({ env });
  const exerciseCatalog = createExerciseCatalog();
  const checklistCatalog = createChecklistCatalog();
  const clinicalCatalog = createClinicalCatalog();
  const screeningModel = createScreeningModel({
    modelPath: env.screening.modelPath,
    inputName: env.screening.inputName,
  });

  const authService = createAuthService({
    env,
    userRepository,
    verificationCodeRepository,
    passwordHasher,
    tokenProvider,
    verificationCodeFactory,
    verificationNotifier,
  });
  const sessionService = createSessionService({ sessionRepository });
  const exerciseService = createExerciseService({ exerciseCatalog });
  const progressService = createProgressService({ progressRepository });
  const selfRecordService = createSelfRecordService({ checklistCatalog, selfRecordRepository });
  const recordsService = createRecordsService({ recordsRepository });
  const clinicalScoringService = createClinicalScoringService({
    clinicalCatalog,
    clinicalAssessmentRepository,
  });
  const triageService = createTriageService({ clinicalCatalog, triageRepository });
  const screeningService = createScreeningService({
    screeningModel,
    screeningRepository,
    config: env.screening,
  });

  const authController = createAuthController({ authService });
  const sessionController = createSessionController({ sessionService });
  const exerciseController = createExerciseController({ exerciseService });
  const progressController = createProgressController({ progressService });
  const selfRecordController = createSelfRecordController({ selfRecordService });
  const recordsController = createRecordsController({ recordsService });
  const clinicalController = createClinicalController({ clinicalScoringService, clinicalCatalog });
  const triageController = createTriageController({ triageService });
  const screeningController = createScreeningController({ screeningService });

  const authMiddleware = createAuthMiddleware({ tokenProvider });

  return {
    env,
    db,
    authMiddleware,
    controllers: {
      authController,
      sessionController,
      exerciseController,
      progressController,
      selfRecordController,
      recordsController,
      clinicalController,
      triageController,
      screeningController,
    },
  };
}

module.exports = { createContainer };
