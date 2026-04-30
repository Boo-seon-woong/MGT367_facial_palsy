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

- `backend/`: API 서버 (Express + SQLite)
- `mobile/`: Flutter 앱 (카메라 + Vision + 임상 점수화)

### 주요 엔드포인트

- `GET  /clinical/protocol` — SFGS 프로토콜, 레드플래그 사전 반환
- `POST /clinical/assessment` *(인증)* — 진단 결과 → Sunnybrook 종합점수 + HB 등급 + 권고
- `GET  /clinical/assessment/latest` *(인증)* — 최근 임상 평가
- `GET  /clinical/assessment` *(인증)* — 임상 평가 이력
- `POST /triage/preview` — 인증 없이 트리아지 평가만 미리보기 (응급 안내용)
- `POST /triage/intake` *(인증)* — 트리아지 결과 저장
- `GET  /triage/intake` *(인증)* — 트리아지 이력

### 모바일 화면 흐름

1. **메인 메뉴** — 트리아지/진단/자가기록/이력 진입점
2. **초기 트리아지** — 발병 시점 + FAST/레드플래그 자가보고 → 응급도 안내
3. **SFGS 얼굴 진단** — 휴지기 + 5표정 자동 측정(각 5초)
4. **임상 결과** — Sunnybrook 종합 점수, HB 등급, 이마 보존 여부, 표정별 점수, 권고 액션
5. **FaCE Scale 자가기록** — 환자 자가보고로 일상 영향 추적
6. **이력** — 진단/자가기록 통합 추이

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
npm run db:setup:local
npm run migrate    # clinical_assessments / triage_intakes 테이블 자동 생성
npm start
```

### Mobile

```bash
cd mobile
flutter pub get
flutter run -d android
```

`.env`에서 운영 시 변경 필요 항목: `HOST`, `PORT`, `JWT_SECRET`, `SMTP_*`.

## 서버리스/배포

서버리스 배포는 기존 가이드와 동일합니다.

```bash
cd backend
npm run build           # serverless handler
SERVER_MODE=on npm run build  # 일반 Node 서버 산출물
```

SQLite 파일 저장은 영속 디스크가 보장되는 환경에서만 사용합니다.

## 참고 문헌

- Ross BG, Fradet G, Nedzelski JM. *Development of a sensitive clinical facial grading system.* Otolaryngol Head Neck Surg. 1996.
- House JW, Brackmann DE. *Facial nerve grading system.* Otolaryngol Head Neck Surg. 1985.
- Banks CA, Bhama PK, Park J, Hadlock CR, Hadlock TA. *Clinician-Graded Electronic Facial Paralysis Assessment: The eFACE.* Plast Reconstr Surg. 2015.
- Kahn JB, Gliklich RE, Boyev KP, Stewart MG, Metson RB, McKenna MJ. *The Facial Clinimetric Evaluation Scale: a patient-graded instrument for facial paralysis.* Laryngoscope. 2001.
- Baugh RF et al. *Clinical practice guideline: Bell's palsy.* AAO-HNS. 2013 (개정 진행).
- Heinrich A et al. *Deep learning-based automatic facial symmetry scoring in peripheral facial palsy.* Sci Rep. 2025.
- Guarin DL et al. *Toward an Automatic System for Computer-Aided Assessment in Facial Palsy (Emotrics).* 2019.

## 분업 가이드

- 모델/비전팀: `mobile/lib/vision/contracts`, `mobile/lib/vision/*`
- 임상 점수팀: `mobile/lib/features/clinical/*`, `backend/src/modules/clinical/*`, `backend/src/modules/triage/*`, `backend/src/infrastructure/catalog/clinicalCatalog.js`
- 앱플로우/UI팀: `mobile/lib/features/*`, `mobile/lib/state/app_controller.dart`, `mobile/lib/ui/*`
- 백엔드 도메인팀: `backend/src/modules/*`
- 백엔드 인프라팀: `backend/src/infrastructure/*`
- API 인터페이스팀: `backend/src/interfaces/http/*`

실행 검증
1. 백엔드: `npm run migrate && npm run dev`
2. 모바일: `flutter pub get && flutter run`

# APK build

```bash
cd mobile
flutter clean
flutter pub get
flutter build apk --release
```

서버 모드(원격 동기화 포함):
```bash
flutter build apk --release --dart-define=SERVER_MODE=on
```
