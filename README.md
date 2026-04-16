# New Face (책임분리 재구현)

`face` 프로젝트를 기능은 유지하면서 책임 분리를 강화한 구조로 `new_face`에 재구현했습니다.

## 디렉토리

- `backend`: API 서버 (모듈/계층 분리)
- `mobile`: Flutter 앱 (기능 코디네이터 + 비전 모델 포트 분리)

## 핵심 목표

- 얼굴 인식/분류 모델은 **포트 인터페이스 교체만으로 연결 가능**
- 백엔드는 도메인 서비스와 인프라(DB/SMTP/JWT) 분리
- UI 팀, 비전 모델 팀, API 팀이 서로의 내부 구현을 몰라도 병렬 작업 가능

## 실행

### Backend

```bash
cd /root/2026/new_face/backend
cp .env.example .env
npm install
npm run db:setup:local
npm run migrate
npm start
```

### Mobile

```bash
cd /root/2026/new_face/mobile
flutter pub get
flutter run -d android
```

## 서버 배포

배포 서버 IP는 `103.125.219.36` 기준으로 맞춰 두었습니다.

백엔드는 `new_face/backend` 디렉터리만 서버로 복사해도 소스는 충분합니다. 다만 그대로 "복사만" 해서 바로 실행되는 것은 아니고, 서버에서 아래 작업은 반드시 한 번 해야 합니다.

```bash
cd ~/new_face/backend
cp .env.example .env
npm install
npm run db:setup:local
npm run migrate
npm start
```

`.env`에서 최소한 아래 값은 운영값으로 바꿔야 합니다.

- `HOST=0.0.0.0`
- `PORT=3000`
- `JWT_SECRET=<긴 랜덤 문자열>`
- `SMTP_*` 실제 메일 발송 계정 정보

서버 실행 뒤 확인:

```bash
curl http://103.125.219.36:3000/health
```

앱은 안드로이드에서 기본적으로 `http://103.125.219.36:3000`를 보도록 변경했습니다. 다른 서버로 붙여야 하면 빌드 시 `--dart-define=API_BASE_URL=http://<server-ip>:3000`로 덮어쓸 수 있습니다.

모바일 앱도 기본값은 `SERVER_MODE=off`입니다. 이 상태로 빌드하면 로그인/회원가입 없이 로컬 모드로 바로 진입하며, 원격 동기화는 수행하지 않습니다. 로그인 기능이 필요한 APK는 아래처럼 서버 모드를 켜서 빌드합니다.

```bash
flutter build apk --release --dart-define=SERVER_MODE=on
```

## 서버리스 빌드

백엔드는 같은 Express 앱을 서버리스 핸들러 또는 기존 서버 실행형으로 빌드할 수 있습니다. 기본값은 `server mode off`이며, 이때 `dist/index.js`는 `handler`를 export하고 포트를 열지 않습니다.

```bash
cd /root/2026/new_face/backend
npm run build
```

기존처럼 `app.listen()`을 포함한 서버 실행형 산출물이 필요하면 빌드 시 옵션을 켭니다.

```bash
npm run build -- --server-mode=on
# 또는
SERVER_MODE=on npm run build
```

산출물은 `backend/dist`에 생성됩니다.

- `server mode off` 기본값: 서버리스 배포용, `require('./dist').handler`
- `server mode on`: 일반 Node 서버 배포용, `node dist/index.js`

현재 DB 구현은 SQLite 파일 기반이므로 서버리스 운영 환경에서는 영속 디스크가 보장되는 런타임이 아니라면 외부 DB로 교체해야 합니다.

## 분업 가이드

- 모델/비전팀: `mobile/lib/vision/contracts`, `mobile/lib/vision/*`
- 앱플로우/UI팀: `mobile/lib/features/*`, `mobile/lib/state/app_controller.dart`, `mobile/lib/ui/*`
- 백엔드 도메인팀: `backend/src/modules/*`
- 백엔드 인프라팀: `backend/src/infrastructure/*`
- API 인터페이스팀: `backend/src/interfaces/http/*`


실행 검증
  1. 백엔드 npm run migrate && npm run dev
  2. 모바일 flutter pub get && flutter run


# apk build
  cd /root/2026/new_face/mobile
  flutter clean
  flutter pub get
  flutter build apk --release
