<div align="center">

# New Face

**카메라 1대로 안면마비를 평가·선별하는 임상 보조 프로토타입**

6단계 표정에서 좌우 비대칭·운동량을 추출해 임상 검증된 척도로 정량화하고,
정면 사진 1장으로 안면마비 의심 여부를 보조 선별합니다.

`Flutter` · `Node.js / Express` · `SQLite` · `EfficientNet-B0` · `ONNX Runtime` · `PyTorch Mobile` · `ML Kit`

</div>

---

> ⚠️ **의료 면책** — 본 도구는 연구·교육용 프로토타입입니다. 자동 측정·선별 결과는
> **확정 진단이 아니며**, 증상이 있으면 반드시 의료진의 평가를 받으세요.

---

## 무엇을 하는가

| 영역 | 입력 | 산출 |
| --- | --- | --- |
| **휴지기 비대칭** | 무표정 5초 측정 시 좌우 안검열/비순구/입꼬리 좌표 차이 | Sunnybrook resting score (0–20) |
| **수의 운동** | 5표정(이마 주름잡기, 가벼운 눈감기, 입벌리고 미소, 코주름, 입술 오므림) 각 5초, 영향 측 vs 비영향 측 진폭 비율 | Sunnybrook voluntary score (20–100) |
| **동기 운동(synkinesis)** | 표정 시 비목표 부위 활성화 | Sunnybrook synkinesis score (0–15) |
| **종합** | composite = voluntary − resting − synkinesis | Sunnybrook composite (0–100), House-Brackmann grade (I–VI) |
| **이마 보존(forehead sparing)** | 이마 운동 정상 + 하부 안면 약화 + 일측성 | **중추성(뇌졸중) 의심 → 즉시 응급실** |
| **발병 시점 + 동반 증상** | 사용자 자가보고 (FAST, 양측성, 수포, 청력저하 등) | 응급/긴급/외래/관찰 권고 트리아지 |
| **AI 이진 선별** | 정면 사진 1장 | 안면마비(Patient)/정상(Normal) 보조 선별 |
| **자가보고 추적** | FaCE Scale 8개 도메인 | 일상 영향(눈/구강/사회/연합운동) 추적 |

채점 척도는 임상에서 검증된 다음 도구를 참조합니다.

- **Sunnybrook Facial Grading System (SFGS)** — Ross BG, Fradet G, Nedzelski JM (1996)
- **House-Brackmann Grading (I–VI)** — House JW, Brackmann DE (1985)
- **FaCE Scale (Facial Clinimetric Evaluation)** — Kahn JB et al. (2001)
- **AAO-HNS Bell's palsy 가이드라인** (2013, 2023 update) — 72시간 골든타임, 레드플래그
- **FAST(뇌졸중 증상)** — 즉시 응급실 안내

---

## 아키텍처

```
┌─────────────────┐      HTTP/JSON       ┌──────────────────────┐
│  mobile/ (Flutter)│ ───────────────────▶ │  backend/ (Express)   │
│                   │                      │  better-sqlite3       │
│  · ML Kit 얼굴검출 │ ◀─────────────────── │  JWT 인증 · 임상 채점  │
│  · 비전 파이프라인 │                      │  ONNX 선별(폴백)       │
│  · 온디바이스 선별 │                      └──────────────────────┘
│    (PyTorch Lite) │
└─────────────────┘
         ▲  .ptl / .onnx 배포
         │
┌────────┴────────────────────────────────────────────────────┐
│  facial_palsy_project/ (Python)                               │
│  도메인-로버스트 재학습 → ONNX + TorchScript Lite → 배포      │
│  automate.py: faces → manifest → train → eval → export → deploy│
└──────────────────────────────────────────────────────────────┘
```

### `backend/` — Express + SQLite API 서버

```
src/
  bootstrap/                 createApp / DI 컨테이너
  config/                    환경 변수 로딩
  infrastructure/
    catalog/                 임상/체크리스트/운동 카탈로그
    db/                      schema.sql, migrate.js, sqliteClient
    ml/                      onnxScreeningModel (ONNX 추론 어댑터, optional deps)
    notification/            이메일 인증 발송 어댑터
    repositories/            도메인별 SQLite 리포지터리
    security/                패스워드 해셔, JWT, 인증 코드 팩토리
  interfaces/http/
    controllers/             각 라우터의 컨트롤러
    middleware/authMiddleware.js
    routes/                  라우터 정의 (auth/clinical/triage/screening/…)
  modules/                   도메인 서비스
    auth · clinical · triage · screening · session · records · selfRecord · exercise · progress
  shared/                    asyncHandler, 에러, validators
  server.js / serverless.js  진입점 · runtime.js  빌드 산출물 부트스트랩
ml/                          pth→ONNX 변환 스크립트 + placeholder 생성기 + 모델 산출물(.onnx)
scripts/                     build.js, setup-local-db.sh, screening_smoke_test.js
data/                        로컬 SQLite DB 파일 (개발용)
```

### `mobile/` — Flutter 앱

```
lib/
  api/backend_client.dart    백엔드 HTTP 클라이언트
  camera/                    카메라 프로브/스트림 서비스
  core/
    config/app_config.dart   서버 모드 / 엔드포인트 등 빌드타임 설정
    models/                  앱·임상·비전·선별 데이터 모델
    theme/app_theme.dart
  data/
    checklist/               FaCE 자가보고 문항
    clinical/                SFGS 프로토콜 정의
    local/local_store.dart   로컬 캐시 (shared_preferences)
  features/                  화면 코디네이터(피처 단위 상태/플로우)
    auth · clinical · diagnosis · records · screening
  state/                     app_controller, auth_stage
  ui/
    screens/                 auth · main · triage · diagnosis · clinical · self_record · history · screening
    widgets/                 카메라 오버레이, 추이 차트
  vision/
    contracts/vision_ports.dart   인터페이스(포트)
    face_detection/          Google ML Kit Face Detection 검출기
    landmark/                ML Kit 컨투어/랜드마크 추출기 (미지원 플랫폼은 합성 폴백)
    classifier/              임계값 기반 표정 보조 분류기 (모델 교체 지점)
    features/                좌우 대칭/운동 지표 추출
    inference/               파이프라인 + 피드백 엔진
  main.dart  app.dart        앱 진입점
android/app/src/main/        MainActivity.kt(온디바이스 선별 채널) + assets/*.ptl
```

### `facial_palsy_project/` — 도메인-로버스트 학습 파이프라인 (Python)

```
automate.py                  faces→manifest→train→eval→export→deploy→smoke (8단계, 1커맨드)
scripts/
  prepare_faces.py           얼굴 검출+crop, 배경 패치 수집 (OpenCV Haar, 네트워크 불필요)
  download_ffhq.py           FFHQ 정상 얼굴 2,000장 확보
  build_manifest_robust.py   환자 단위(patient-level) 매니페스트
  robust_common.py           render_scene — 얼굴을 랜덤 배경/스케일 장면에 합성
  robust_dataset.py          학습 데이터셋
  train_robust.py            EfficientNet-B0 학습 (weight decay + label smoothing)
  evaluate_robust.py         Scene / Face-only / Raw-squash 3-view 평가
  export_onnx.py             단일파일 ONNX (가중치 내장)
  export_torchscript_lite.py 모바일용 TorchScript Lite (.ptl)
outputs/                     학습 산출물 (가중치/메트릭, gitignore)
```

> 자세한 내용은 [`facial_palsy_project/ROBUST_PIPELINE.md`](facial_palsy_project/ROBUST_PIPELINE.md),
> 백엔드 ONNX 연동은 [`backend/ml/README.md`](backend/ml/README.md) 참고.

---

## AI 이진 선별 모델

정면 사진 1장에서 안면마비(Patient) vs 정상(Normal)을 빠르게 가리는 **보조 선별**
기능입니다. SFGS 정밀 진단과는 별개입니다.

### 추론 경로 (2단계 폴백)

1. **온디바이스 (Android, 우선)** — `MainActivity.kt`가 `pytorch_android_lite`로
   `assets/screening_efficientnet_b0.ptl`(EfficientNet-B0, TorchScript Lite)을 로드해
   기기 내에서 추론. 입력 `[1,3,224,224]`·ImageNet 정규화, threshold 0.82.
2. **백엔드 ONNX (폴백 / iOS·웹)** — 온디바이스 모델이 없으면 `/screening/analyze`
   (미저장) 또는 로그인 시 `/screening/intake`(저장)로 백엔드 추론.
   `onnxruntime-node` + `sharp`(둘 다 **optional**)이 있을 때 동작하며, 없으면
   `available:false`로 폴백합니다.

I/O 계약은 두 경로 모두 동일합니다.

```text
input  [N,3,224,224] float32, ImageNet-normalized RGB
logits [N,2]          class 0 = Normal, class 1 = Patient → softmax
```

### 모델은 어떻게 학습되는가 (도메인-로버스트 파이프라인)

초기 모델은 **배경 단서에 의존하는 shortcut** 문제가 있었습니다 — Patient(YFP,
배경 있는 임상사진) vs Normal(FFHQ, 배경 없는 스튜디오 포트레이트)을 배경만으로
구분(검증 AUC가 1 epoch 만에 1.0). 일반 셀피가 임상 도메인처럼 보여 정상도
Patient로 오분류되는 위양성이 발생했습니다.

`facial_palsy_project/`는 이를 **얼굴 crop + 장면 합성**으로 해결합니다 — 모든
이미지를 얼굴 crop으로 정렬하고, 두 클래스 공통 배경 풀에서 랜덤 배경/스케일/회전
장면에 합성해 배경·프레이밍이 라벨 정보를 갖지 못하게 만듭니다. 그 결과 모델은
얼굴 단서만 학습합니다.

```bash
cd facial_palsy_project
python -m venv .venv && .venv/bin/pip install torch torchvision && .venv/bin/pip install -r requirements.txt
.venv/bin/python automate.py --epochs 10
```

`automate.py`가 학습 → 평가 → 단일파일 ONNX + TorchScript Lite export → 백엔드
(`backend/ml/models`, `backend/dist/ml/models`)·모바일(`android/.../assets`) 배포 →
백엔드 서빙 스모크 테스트까지 한 번에 수행합니다.

### 프로토타입: 학습 없이 즉시 작동

가중치 없이도 임의 가중치 placeholder ONNX로 **실제 추론 파이프라인**을 끝까지
돌릴 수 있습니다(정확도는 무의미).

```bash
cd backend
npm install onnxruntime-node sharp
python3 -m venv /tmp/onnxvenv && /tmp/onnxvenv/bin/pip install onnx numpy
/tmp/onnxvenv/bin/python ml/make_placeholder_onnx.py
curl localhost:3000/screening/status     # available:true
```

UI 점검만 필요하면 `.env`에 `SCREENING_FALLBACK_STUB=on`(이미지 해시 기반 더미,
`is_stub:true`, **의학적 의미 없음**)도 가능합니다.

### ⚠️ 데이터 한계 (정직한 고지)

배경 shortcut은 위 파이프라인으로 해결되었지만, **환자 데이터 자체가 적습니다** —
`archive/`에 안면마비 환자 식별자가 약 24명(16 train / 4 val / 4 test)뿐입니다.
정상 특이도(specificity)는 FFHQ 2,000개 식별자로 신뢰할 만하지만, 환자
**민감도(sensitivity)**, 특히 **경증** 케이스는 제한적이며 알려진 환자에 대해
낙관적으로 측정됩니다. 더 많은 환자 데이터 수집이 필요하며, 모델링만으로
16-식별자 학습셋을 보완할 수는 없습니다. 따라서 **확정 진단이 아닌 보조 선별
정보**로만 사용해야 합니다.

---

## HTTP 엔드포인트

| 라우트 | 인증 | 설명 |
| --- | :---: | --- |
| `GET  /health` | – | 헬스 체크 |
| `POST /auth/register` | – | 이메일/비밀번호 가입 + 인증 코드 발송 |
| `POST /auth/login` | – | 로그인 → JWT |
| `POST /auth/verify-email` | – | 이메일 인증 코드 확인 |
| `POST /auth/resend-verification` | – | 인증 코드 재발송 |
| `GET  /auth/me` | ✅ | 현재 사용자 |
| `GET  /clinical/protocol` | – | SFGS 프로토콜·레드플래그 사전 |
| `POST /clinical/assessment` | ✅ | 진단 결과 저장 → Sunnybrook 종합점수 + HB 등급 + 권고 |
| `GET  /clinical/assessment/latest` | ✅ | 최근 임상 평가 |
| `GET  /clinical/assessment` | ✅ | 임상 평가 이력 |
| `POST /triage/preview` | – | 비로그인 자가 트리아지 미리보기 (응급 안내) |
| `POST /triage/intake` | ✅ | 트리아지 결과 저장 |
| `GET  /triage/intake` | ✅ | 트리아지 이력 |
| `GET  /screening/status` | – | 이진 선별 모델 가용성/의존성 상태 |
| `POST /screening/analyze` | – | 사진 1장 → Patient/Normal 보조 선별 (미저장) |
| `POST /screening/intake` | ✅ | 선별 분석 + 결과 저장 |
| `GET  /screening/history` | ✅ | 선별 이력 |
| `POST /session/start` | ✅ | 진단/운동 세션 시작 |
| `POST /session/result` | ✅ | 세션 결과(표정별 점수/지표) 업로드 |
| `GET  /records/overview` | ✅ | 진단·자가기록 통합 요약 |
| `GET  /progress` | ✅ | 추이/진행도 |
| `GET  /self-record/checklist` | ✅ | FaCE 자가보고 문항 |
| `GET  /self-record` | ✅ | 자가기록 이력 |
| `POST /self-record` | ✅ | 자가기록 제출 |
| `GET  /exercise/list` | – | 운동 카탈로그 |

---

## 모바일 화면 흐름

1. **인증** — 이메일/비밀번호 + 이메일 인증 코드 확인
2. **메인 메뉴** — 트리아지/진단/AI 선별검사/자가기록/이력 진입점
3. **초기 트리아지** — 발병 시점 + FAST/레드플래그 자가보고 → 응급도 안내
4. **카메라 디스커버리 → SFGS 얼굴 진단** — 휴지기 + 5표정 자동 측정(각 5초)
5. **임상 결과** — Sunnybrook 종합 점수, HB 등급, 이마 보존 여부, 표정별 점수, 권고 액션
6. **AI 선별검사** — 정면 사진 1장으로 안면마비 의심 여부 보조 선별
7. **FaCE Scale 자가기록** — 환자 자가보고로 일상 영향 추적
8. **이력** — 진단/자가기록 통합 추이

### 비전 파이프라인

- **얼굴 검출/랜드마크**: `google_mlkit_face_detection`(Android/iOS).
  미지원 플랫폼은 합성 폴백 박스로 동작.
- **표정 분류**: `lib/vision/classifier/movement_classifier.dart` — 현재는 임계값
  기반 보조 분류기. 모델로 교체하려면 `MovementModelPort` 구현체만 교체하면 됩니다
  (`lib/vision/contracts/vision_ports.dart`).
- 좌우 대칭/운동 지표는 `lib/vision/features/feature_extractor.dart`가 산출하고
  `lib/vision/inference/vision_pipeline.dart`가 표정 단계별로 집계합니다.

---

## 실행

### Backend

```bash
cd backend
cp .env.example .env
npm install
npm run db:setup:local    # 로컬 SQLite 디렉토리/권한 준비
npm run migrate           # schema.sql 적용 (users / clinical_assessments / triage_intakes / sessions / records 등)
npm start                 # 또는 npm run dev (--watch)
npm run check             # server.js / serverless.js / build.js 구문 점검
```

`.env`에서 운영 시 변경 필요: `HOST`, `PORT`, `JWT_SECRET`, `JWT_EXPIRES_IN`,
`VERIFICATION_CODE_EXPIRES_MIN`, `SMTP_*`, `DATABASE_PATH`,
`SCREENING_MODEL_PATH`, `SCREENING_THRESHOLD`, `SCREENING_FALLBACK_STUB`.

### Mobile

```bash
cd mobile
flutter pub get
flutter run -d android
```

원격 동기화(서버 모드)로 실행:

```bash
flutter run --dart-define=SERVER_MODE=on
```

### APK 빌드

```bash
cd mobile
flutter clean && flutter pub get
flutter build apk --release
flutter build apk --release --dart-define=SERVER_MODE=on   # 원격 동기화 포함
```

### 서버리스 / 배포

```bash
cd backend
npm run build              # 환경에 맞춰 산출물 생성
npm run build:serverless   # serverless-http 핸들러
npm run build:server       # 일반 Node 서버 산출물
npm run start:dist         # dist/index.js 실행
```

> SQLite 파일 저장은 영속 디스크가 보장되는 환경에서만 사용합니다. 서버리스
> 환경에서는 외부 DB로 교체가 필요합니다.

---

## 기술적 한계

- 본 도구는 카메라 1대로 측정한 자동 추정치입니다.
- 자동 채점 임계값은 공개된 자동 SFGS 연구(Heinrich 2025, Banks 2015 등)를 참조해
  휴리스틱으로 매핑되었습니다.
- 카메라 품질, 조명, 두부 자세, 화장/수염, 안경 등의 영향으로 측정값은 변동됩니다.
- 양측성 마비, 다른 뇌신경 침범, 종양/외상 등은 본 도구가 식별하지 못합니다.
- AI 선별 모델의 환자 민감도는 학습 데이터(환자 ~24명)의 제약을 받습니다.

---

## 분업 가이드

- **모델/비전팀**: `mobile/lib/vision/*`, 선별 모델은 `facial_palsy_project/*` +
  `backend/ml/*` + `backend/src/infrastructure/ml/*` + `mobile/android/.../MainActivity.kt`
- **임상 점수팀**: `mobile/lib/features/clinical/*`, `mobile/lib/data/clinical/clinical_protocol.dart`,
  `backend/src/modules/{clinical,triage}/*`, `backend/src/infrastructure/catalog/clinicalCatalog.js`
- **앱 플로우/UI팀**: `mobile/lib/features/*`, `mobile/lib/state/*`, `mobile/lib/ui/{screens,widgets}/*`, `mobile/lib/app.dart`
- **백엔드 도메인팀**: `backend/src/modules/*`
- **백엔드 인프라팀**: `backend/src/infrastructure/*` (db, repositories, catalog, security, notification)
- **API 인터페이스팀**: `backend/src/interfaces/http/{routes,controllers,middleware}/*`, `backend/src/bootstrap/*`

---

## 참고 문헌

- Ross BG, Fradet G, Nedzelski JM. *Development of a sensitive clinical facial grading system.* Otolaryngol Head Neck Surg. 1996.
- House JW, Brackmann DE. *Facial nerve grading system.* Otolaryngol Head Neck Surg. 1985.
- Banks CA, Bhama PK, Park J, Hadlock CR, Hadlock TA. *Clinician-Graded Electronic Facial Paralysis Assessment: The eFACE.* Plast Reconstr Surg. 2015.
- Kahn JB, Gliklich RE, Boyev KP, Stewart MG, Metson RB, McKenna MJ. *The Facial Clinimetric Evaluation Scale.* Laryngoscope. 2001.
- Baugh RF et al. *Clinical practice guideline: Bell's palsy.* AAO-HNS. 2013.
- Heinrich A et al. *Deep learning-based automatic facial symmetry scoring in peripheral facial palsy.* Sci Rep. 2025.
- Guarin DL et al. *Toward an Automatic System for Computer-Aided Assessment in Facial Palsy (Emotrics).* 2019.
