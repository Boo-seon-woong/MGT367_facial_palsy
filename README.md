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
    modules/                   도메인 서비스 (auth/clinical/triage/screening/
                               session/records/selfRecord/exercise/progress)
      screening/               안면마비 이진 선별(EfficientNet-B0) 서비스
    infrastructure/ml/         onnxScreeningModel (ONNX 추론 어댑터, optional deps)
    shared/                    asyncHandler, 에러, 유틸
    server.js / serverless.js  진입점
    runtime.js                 빌드 산출물용 런타임 부트스트랩
  ml/                          pth→ONNX 변환 스크립트 + 모델 산출물(.onnx)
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
      auth/  clinical/  diagnosis/  records/  screening/
    state/                     app_controller, auth_stage
    ui/
      screens/                 auth, main, triage, diagnosis, clinical,
                               self_record, history
      widgets/                 카메라 오버레이, 추이 차트
    vision/
      contracts/vision_ports.dart   인터페이스(포트)
      face_detection/          Google ML Kit Face Detection 검출기
      landmark/                ML Kit 컨투어/랜드마크 추출기
                               (미지원 플랫폼은 합성 폴백)
      classifier/              임계값 기반 표정 보조 분류기
                               (TFLite 모델 교체 지점)
      features/                좌우 대칭/운동 지표 추출
      inference/               파이프라인 + 피드백 엔진
    main.dart  app.dart        앱 진입점
```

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
| `GET  /screening/status` | - | 이진 선별 모델 가용성/의존성 상태 |
| `POST /screening/analyze` | - | 사진 1장 → 안면마비(Patient)/정상(Normal) 보조 선별 (미저장) |
| `POST /screening/intake` | ✅ | 선별 분석 + 결과 저장 |
| `GET  /screening/history` | ✅ | 선별 이력 |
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
5-1. **AI 선별검사** — 정면 사진 1장으로 안면마비 의심 여부 보조 선별(EfficientNet-B0 이진 모델)
6. **FaCE Scale 자가기록** — 환자 자가보고로 일상 영향 추적
7. **이력** — 진단/자가기록 통합 추이

### 비전 파이프라인

- **얼굴 검출/랜드마크**: `google_mlkit_face_detection` (Android/iOS).
  미지원 플랫폼은 합성 폴백 박스로 동작.
- **표정 분류**: `lib/vision/classifier/movement_classifier.dart` —
  현재는 임계값 기반 보조 분류기. TFLite 모델로 교체하려면
  `MovementModelPort` 구현체만 갈아끼우면 됩니다
  (`lib/vision/contracts/vision_ports.dart` 참고).
- 좌우 대칭/운동 지표는 `lib/vision/features/feature_extractor.dart`에서 산출 후
  `lib/vision/inference/vision_pipeline.dart`가 표정 단계별 결과로 집계합니다.

## AI 이진 선별 모델 (EfficientNet-B0)

`FFHQ_YFP.ipynb` 가 학습하는 안면마비(Patient) vs 정상(Normal) 이진 분류기를
백엔드 ONNX 추론으로 이식한 **보조 선별** 기능입니다. SFGS 정밀 진단과 별개로,
정면 사진 1장에서 빠르게 의심 여부를 선별합니다.

- 추론 위치: 백엔드(`onnxruntime-node` + `sharp`, 둘 다 **optional**).
- 어댑터: `backend/src/infrastructure/ml/onnxScreeningModel.js`
- 서비스/라우트: `backend/src/modules/screening/*`, `backend/src/interfaces/http/{routes,controllers}/screening*`
- 변환 스크립트/문서: `backend/ml/`(`convert_to_onnx.py`, `README.md`)
- 모바일: `lib/features/screening/*`, `lib/ui/screens/screening/screening_page.dart`, 메인 메뉴 `AI 선별검사` 카드

활성화(요약 — 자세한 내용은 `backend/ml/README.md`):

1. `FFHQ_YFP.ipynb` 로 학습 → `best_model_binary.pth` 확보
2. `python backend/ml/convert_to_onnx.py --weights best_model_binary.pth` → `backend/ml/models/screening_efficientnet_b0.onnx`
3. `cd backend && npm install onnxruntime-node sharp` (optionalDependencies, 환경에 따라 자동 설치)
4. `curl localhost:3000/screening/status` 가 `available:true` 이면 추론 활성화

모델/의존성이 없으면 `available:false` 로 폴백하며(앱은 "모델 미배포" 표시),
`SCREENING_FALLBACK_STUB=on` 으로 UI 점검용 더미 결과를 받을 수 있습니다(의학적 의미 없음).

**프로토타입(학습 전 즉시 작동):** 가중치 없이도 임의 가중치 placeholder ONNX 로
실제 추론 파이프라인을 돌릴 수 있습니다 — `npm install onnxruntime-node sharp` 후
`python backend/ml/make_placeholder_onnx.py`. 자세한 내용은 `backend/ml/README.md` §0.

> ⚠️ **모델 한계**: 노트북의 마스킹 실험(cell 17–18)에서 이 모델이 배경 단서에
> 크게 의존(데이터셋 shortcut)함이 확인되었습니다 — 배경을 가리면 경증 환자
> 정확도가 0.91→0.15 로 붕괴. 실제 촬영 사진에서는 신뢰도가 낮을 수 있으므로
> **확정 진단이 아닌 보조 선별 정보**로만 사용해야 합니다.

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

- **모델/비전팀**: `mobile/lib/vision/contracts`, `mobile/lib/vision/{face_detection,landmark,classifier,features,inference}`, 이진 선별 모델은 `backend/ml/*` + `backend/src/infrastructure/ml/*`
- **임상 점수팀**: `mobile/lib/features/clinical/*`, `mobile/lib/data/clinical/clinical_protocol.dart`, `backend/src/modules/{clinical,triage}/*`, `backend/src/infrastructure/catalog/clinicalCatalog.js`
- **앱 플로우/UI팀**: `mobile/lib/features/*`, `mobile/lib/state/*`, `mobile/lib/ui/{screens,widgets}/*`, `mobile/lib/app.dart`
- **백엔드 도메인팀**: `backend/src/modules/*` (auth/clinical/triage/screening/session/records/selfRecord/exercise/progress)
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
