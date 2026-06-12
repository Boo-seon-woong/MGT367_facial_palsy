PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  email TEXT UNIQUE NOT NULL,
  password_hash TEXT NOT NULL,
  display_name TEXT,
  email_verified INTEGER NOT NULL DEFAULT 0 CHECK (email_verified IN (0, 1)),
  verified_at TEXT,
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE TABLE IF NOT EXISTS exercise_sessions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_id TEXT,
  started_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  ended_at TEXT
);

CREATE TABLE IF NOT EXISTS exercise_results (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL REFERENCES exercise_sessions(id) ON DELETE CASCADE,
  exercise_type TEXT NOT NULL,
  score REAL NOT NULL,
  symmetry REAL NOT NULL,
  confidence REAL,
  motion_amplitude REAL,
  left_activation REAL,
  right_activation REAL,
  duration_ms INTEGER,
  captured_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE TABLE IF NOT EXISTS facial_metrics (
  id TEXT PRIMARY KEY,
  result_id TEXT NOT NULL REFERENCES exercise_results(id) ON DELETE CASCADE,
  metric_name TEXT NOT NULL,
  metric_value REAL NOT NULL
);

CREATE TABLE IF NOT EXISTS email_verification_codes (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  code_hash TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  consumed_at TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE TABLE IF NOT EXISTS self_assessment_records (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  total_score INTEGER NOT NULL,
  severity_label TEXT NOT NULL,
  answers TEXT NOT NULL,
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- Sunnybrook(SFGS) / House-Brackmann 기반 임상 평가 스냅샷.
-- 카메라 추출 지표를 표준 척도로 정량화한 1회 평가 결과.
CREATE TABLE IF NOT EXISTS clinical_assessments (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  session_id TEXT REFERENCES exercise_sessions(id) ON DELETE SET NULL,
  resting_symmetry_score REAL NOT NULL,        -- Sunnybrook resting (0..20)
  voluntary_movement_score REAL NOT NULL,       -- Sunnybrook voluntary (20..100)
  synkinesis_score REAL NOT NULL,               -- Sunnybrook synkinesis (0..15)
  composite_score REAL NOT NULL,                -- Sunnybrook composite (0..100)
  hb_grade INTEGER NOT NULL,                    -- House-Brackmann (1..6)
  forehead_movement_score REAL NOT NULL,        -- 이마(전두근) 운동 정도 0..1
  forehead_spared INTEGER NOT NULL DEFAULT 0,   -- 이마 보존 여부 (중추성 시사)
  affected_side TEXT,                           -- 'left' | 'right' | 'bilateral' | 'none'
  red_flags TEXT NOT NULL DEFAULT '[]',         -- JSON array of red-flag codes
  recommendation TEXT NOT NULL,                 -- 'er_now' | 'urgent_72h' | 'specialist_referral' | 'routine_specialist' | 'monitor'
  raw_metrics TEXT,                             -- JSON dump of per-stage metrics
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- 환자 자가보고 트리아지(발병 시점 + 동반증상 + 레드플래그).
CREATE TABLE IF NOT EXISTS triage_intakes (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  onset_at TEXT,                                -- 사용자 입력 발병 시각 (ISO)
  hours_since_onset REAL,                       -- 계산된 경과 시간(시간 단위)
  within_72h INTEGER NOT NULL DEFAULT 0,
  bilateral INTEGER NOT NULL DEFAULT 0,
  recurrent INTEGER NOT NULL DEFAULT 0,
  vesicular_rash INTEGER NOT NULL DEFAULT 0,    -- Ramsay Hunt 의심
  hearing_loss INTEGER NOT NULL DEFAULT 0,
  vertigo INTEGER NOT NULL DEFAULT 0,
  severe_headache INTEGER NOT NULL DEFAULT 0,
  arm_weakness INTEGER NOT NULL DEFAULT 0,      -- FAST: Arm
  speech_difficulty INTEGER NOT NULL DEFAULT 0, -- FAST: Speech
  vision_change INTEGER NOT NULL DEFAULT 0,
  progressive_worsening INTEGER NOT NULL DEFAULT 0,
  no_improvement_3mo INTEGER NOT NULL DEFAULT 0,
  recommendation TEXT NOT NULL,
  red_flags TEXT NOT NULL DEFAULT '[]',
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- 이진 선별 모델(EfficientNet-B0) 결과 스냅샷.
-- 정지 영상 1장에 대한 안면마비(Patient) vs 정상(Normal) 보조 선별 결과.
CREATE TABLE IF NOT EXISTS screening_results (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  label TEXT NOT NULL,                          -- 'patient' | 'normal'
  prob_patient REAL NOT NULL,                   -- P(Patient) 0..1
  prob_normal REAL NOT NULL,                    -- P(Normal) 0..1
  confidence REAL NOT NULL,                      -- 예측 클래스 확률 0..1
  threshold REAL NOT NULL,                       -- 분류 임계값
  model_version TEXT NOT NULL,                   -- 모델 식별자
  is_stub INTEGER NOT NULL DEFAULT 0,            -- 모델 미배포 stub 결과 여부
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);
CREATE INDEX IF NOT EXISTS idx_sessions_user_id ON exercise_sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_results_session_id ON exercise_results(session_id);
CREATE INDEX IF NOT EXISTS idx_results_captured_at ON exercise_results(captured_at);
CREATE INDEX IF NOT EXISTS idx_email_codes_user_id ON email_verification_codes(user_id);
CREATE INDEX IF NOT EXISTS idx_email_codes_expires_at ON email_verification_codes(expires_at);
CREATE INDEX IF NOT EXISTS idx_self_assessment_user_id ON self_assessment_records(user_id);
CREATE INDEX IF NOT EXISTS idx_self_assessment_created_at ON self_assessment_records(created_at);
CREATE INDEX IF NOT EXISTS idx_clinical_user_id ON clinical_assessments(user_id);
CREATE INDEX IF NOT EXISTS idx_clinical_created_at ON clinical_assessments(created_at);
CREATE INDEX IF NOT EXISTS idx_triage_user_id ON triage_intakes(user_id);
CREATE INDEX IF NOT EXISTS idx_triage_created_at ON triage_intakes(created_at);
CREATE INDEX IF NOT EXISTS idx_screening_user_id ON screening_results(user_id);
CREATE INDEX IF NOT EXISTS idx_screening_created_at ON screening_results(created_at);
