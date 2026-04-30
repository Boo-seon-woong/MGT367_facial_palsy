# New Face — 안면마비 평가 보조 도구 (프로토타입)

본 저장소는 카메라로 촬영된 6단계 안면 표정으로부터 좌우 비대칭/운동량 지표를
추출하고, 다음의 **임상에서 검증된 평가 척도**로 정량화합니다.

- **Sunnybrook Facial Grading System (SFGS)** — Ross BG, Fradet G, Nedzelski JM (1996)
- **House-Brackmann Grading (Grade I–VI)** — House JW, Brackmann DE (1985)
- **FaCE Scale (Facial Clinimetric Evaluation)** — Kahn JB et al. (2001)
- **AAO-HNS Bell's palsy clinical practice guideline** (2013, 2023 update) — 72시간 골든타임, 레드플래그 권고
- **FAST(뇌졸중 증상)** — 즉시 응급실 안내

## 임상적 의미가 부여된 부분

| 영역 | 입력 | 산출 |
| --- | --- | --- |
| **휴지기 비대칭** | 무표정 5초 측정 시 좌우 안검열/비순구/입꼬리 좌표 차이 | Sunnybrook resting score (0–20) |
| **수의 운동** | 5표정(이마 주름잡기, 가벼운 눈감기, 입벌리고 미소, 코주름, 입술 오므림) 각 5초, 영향 측 vs 비영향 측 진폭 비율 | Sunnybrook voluntary score (20–100) |
| **동기 운동(synkinesis)** | 표정 시 비목표 부위 활성화 | Sunnybrook synkinesis score (0–15) |
| **종합** | composite = voluntary − resting − synkinesis | Sunnybrook composite (0–100), House-Brackmann grade (I–VI) |
| **이마 보존(forehead sparing)** | 이마 운동 정상 + 하부 안면 약화 + 일측성 | **중추성(뇌졸중) 의심 → 즉시 응급실** |
| **발병 시점 + 동반 증상** | 사용자 자가보고 (FAST, 양측성, 수포, 청력저하 등) | 응급/긴급/외래/관찰 권고 트리아지 |
| **자가보고 추적** | FaCE Scale 8개 도메인 | 일상 영향(눈/구강/사회/연합운동) 추적 |

## 디렉토리

```
backend/                       Express + SQLite (better-sqlite3) API 서버
  src/
    bootstrap/                 createApp / DI 컨테이너
    config/                    환경 변수 로딩
    infrastructure/
      catalog/                 임상/체크리스트/운동 카탈로그
      db/                      schema.sql, migrate.js, sqliteClient
      notification/            이메일 인증 발송 어댑터
      repositories/            도메인별 SQLite 리포지터리
      security/                패스워드 해셔, JWT, 인증 코드 팩토리
    interfaces/http/
      controllers/             각 라우터의 컨트롤러
      middleware/authMiddleware.js
      routes/                  라우터 정의 (auth/clinical/triage/...)
    modules/                   도메인 서비스 (auth/clinical/triage/session/
                               records/selfRecord/exercise/progress)
    shared/                    asyncHandler, 에러, 유틸
    server.js / serverless.js  진입점
    runtime.js                 빌드 산출물용 런타임 부트스트랩
  scripts/                     build.js, setup-local-db.sh
  data/                        로컬 SQLite DB 파일 (개발용)

mobile/                        Flutter 앱
  lib/
    api/backend_client.dart    백엔드 HTTP 클라이언트
    camera/                    카메라 프로브/스트림 서비스
    core/
      config/app_config.dart   서버 모드 / 엔드포인트 등 빌드타임 설정
      models/                  앱·임상·비전 데이터 모델
      theme/app_theme.dart
    data/
      checklist/               FaCE 자가보고 문항
      clinical/                SFGS 프로토콜 정의
      local/local_store.dart   로컬 캐시 (shared_preferences)
    features/                  화면 코디네이터(피처 단위 상태/플로우)
      auth/  clinical/  diagnosis/  records/
    state/                     app_controller, auth_stage
    ui/
      screens/                 auth, main, triage, diagnosis, clinical,
                               self_record, history
      widgets/                 카메라 오버레이, 추이 차트
    vision/
      contracts/vision_ports.dart   인터페이스(포트)
      face_detection/          BlazeFace TFLite 검출기
      landmark/                FaceMesh TFLite 랜드마크
      classifier/              movement_classifier TFLite
      features/                좌우 대칭/운동 지표 추출
      inference/               파이프라인 + 피드백 엔진
    main.dart  app.dart        앱 진입점
  assets/models/               blazeface / facemesh / movement_classifier
                               (.tflite)
```

`backend/src/legacy/`, `mobile/lib/legacy/`는 이전 구현 보존용이며, 신규 작업은
위 모듈/피처에서 수행합니다.

### HTTP 엔드포인트

| 라우트 | 인증 | 설명 |
| --- | --- | --- |
| `POST /auth/register` | - | 이메일/비밀번호 가입 + 인증 코드 발송 |
| `POST /auth/login` | - | 로그인 → JWT |
| `POST /auth/verify-email` | - | 이메일 인증 코드 확인 |
| `POST /auth/resend-verification` | - | 인증 코드 재발송 |
| `GET  /auth/me` | ✅ | 현재 사용자 |
| `GET  /clinical/protocol` | - | SFGS 프로토콜·레드플래그 사전 |
| `POST /clinical/assessment` | ✅ | 진단 결과 저장 → Sunnybrook 종합점수 + HB 등급 + 권고 |
| `GET  /clinical/assessment/latest` | ✅ | 최근 임상 평가 |
| `GET  /clinical/assessment` | ✅ | 임상 평가 이력 |
| `POST /triage/preview` | - | 비로그인 사용자 자가 트리아지 미리보기 (응급 안내) |
| `POST /triage/intake` | ✅ | 트리아지 결과 저장 |
| `GET  /triage/intake` | ✅ | 트리아지 이력 |
| `POST /session/start` | ✅ | 진단/운동 세션 시작 |
| `POST /session/result` | ✅ | 세션 결과(표정별 점수/지표) 업로드 |
| `GET  /records/overview` | ✅ | 진단·자가기록 통합 요약 |
| `GET  /progress` | ✅ | 추이/진행도 |
| `GET  /selfRecord/checklist` | - | FaCE 자가보고 문항 |
| `GET  /selfRecord` | ✅ | 자가기록 이력 |
| `POST /selfRecord` | ✅ | 자가기록 제출 |
| `GET  /exercise/list` | - | 운동 카탈로그 |

### 모바일 화면 흐름

1. **인증** — 이메일/비밀번호 + 이메일 인증 코드 확인
2. **메인 메뉴** — 트리아지/진단/자가기록/이력 진입점
3. **초기 트리아지** — 발병 시점 + FAST/레드플래그 자가보고 → 응급도 안내
4. **카메라 디스커버리 → SFGS 얼굴 진단** — 휴지기 + 5표정 자동 측정(각 5초)
5. **임상 결과** — Sunnybrook 종합 점수, HB 등급, 이마 보존 여부, 표정별 점수, 권고 액션
6. **FaCE Scale 자가기록** — 환자 자가보고로 일상 영향 추적
7. **이력** — 진단/자가기록 통합 추이

### 비전 파이프라인

- **BlazeFace** (`assets/models/blazeface.tflite`) — 얼굴 검출
- **FaceMesh** (`assets/models/facemesh.tflite`) — 468 랜드마크
- **movement_classifier** (`assets/models/movement_classifier.tflite`) — 표정/움직임 분류
- 보조: `google_mlkit_face_detection`
- 좌우 대칭/운동 지표는 `lib/vision/features/feature_extractor.dart`에서 산출 후
  `lib/vision/inference/vision_pipeline.dart`가 표정 단계별 결과로 집계합니다.

## 기술적 한계

- 본 도구는 카메라 1대로 측정한 자동 추정치입니다.
- 자동 채점 임계값은 공개된 자동 SFGS 연구(Heinrich 2025, Banks 2015 등)의 지표를 참조하여 휴리스틱으로 매핑되었습니다.
- 카메라 품질, 조명, 두부 자세, 화장/수염, 안경 등의 영향으로 자동 측정값은 변동될 수 있습니다.
- 양측성 마비, 다른 뇌신경 침범, 종양/외상 등은 본 도구가 식별하지 못합니다.

## 실행

### Backend

```bash
cd backend
cp .env.example .env
npm install
npm run db:setup:local    # 로컬 SQLite 디렉토리/권한 준비
npm run migrate           # schema.sql 적용 (users / clinical_assessments /
                          # triage_intakes / sessions / records 등 자동 생성)
npm start                 # 또는 npm run dev (--watch)
npm run check             # server.js / serverless.js 구문 점검
```

`.env`에서 운영 시 변경 필요 항목: `HOST`, `PORT`, `JWT_SECRET`,
`JWT_EXPIRES_IN`, `VERIFICATION_CODE_EXPIRES_MIN`, `SMTP_*`, `DATABASE_PATH`.

### Mobile

```bash
cd mobile
flutter pub get
flutter run -d android
```

서버 모드(원격 동기화 사용)로 실행:

```bash
flutter run --dart-define=SERVER_MODE=on
```

## 서버리스/배포

```bash
cd backend
npm run build              # 기본: 환경에 맞춰 산출물 생성
npm run build:serverless   # serverless-http 핸들러
npm run build:server       # 일반 Node 서버 산출물
npm run start:dist         # dist/index.js 실행
```

SQLite 파일 저장은 영속 디스크가 보장되는 환경에서만 사용합니다. 서버리스
환경에서는 외부 DB로 교체가 필요합니다.

### APK 빌드

```bash
cd mobile
flutter clean
flutter pub get
flutter build apk --release
flutter build apk --release --dart-define=SERVER_MODE=on   # 원격 동기화 포함
```

## 분업 가이드

- **모델/비전팀**: `mobile/lib/vision/contracts`, `mobile/lib/vision/{face_detection,landmark,classifier,features,inference}`, `mobile/assets/models/*.tflite`
- **임상 점수팀**: `mobile/lib/features/clinical/*`, `mobile/lib/data/clinical/clinical_protocol.dart`, `backend/src/modules/{clinical,triage}/*`, `backend/src/infrastructure/catalog/clinicalCatalog.js`
- **앱 플로우/UI팀**: `mobile/lib/features/*`, `mobile/lib/state/*`, `mobile/lib/ui/{screens,widgets}/*`, `mobile/lib/app.dart`
- **백엔드 도메인팀**: `backend/src/modules/*` (auth/clinical/triage/session/records/selfRecord/exercise/progress)
- **백엔드 인프라팀**: `backend/src/infrastructure/*` (db, repositories, catalog, security, notification)
- **API 인터페이스팀**: `backend/src/interfaces/http/{routes,controllers,middleware}/*`, `backend/src/bootstrap/*`

실행 검증

1. 백엔드: `npm run migrate && npm run dev`
2. 모바일: `flutter pub get && flutter run`

## 참고 문헌

- Ross BG, Fradet G, Nedzelski JM. *Development of a sensitive clinical facial grading system.* Otolaryngol Head Neck Surg. 1996.
- House JW, Brackmann DE. *Facial nerve grading system.* Otolaryngol Head Neck Surg. 1985.
- Banks CA, Bhama PK, Park J, Hadlock CR, Hadlock TA. *Clinician-Graded Electronic Facial Paralysis Assessment: The eFACE.* Plast Reconstr Surg. 2015.
- Kahn JB, Gliklich RE, Boyev KP, Stewart MG, Metson RB, McKenna MJ. *The Facial Clinimetric Evaluation Scale: a patient-graded instrument for facial paralysis.* Laryngoscope. 2001.
- Baugh RF et al. *Clinical practice guideline: Bell's palsy.* AAO-HNS. 2013 (개정 진행).
- Heinrich A et al. *Deep learning-based automatic facial symmetry scoring in peripheral facial palsy.* Sci Rep. 2025.
- Guarin DL et al. *Toward an Automatic System for Computer-Aided Assessment in Facial Palsy (Emotrics).* 2019.
