# Backend (책임 분리 구조)

## 레이어

- `src/modules/*`: 비즈니스 규칙(Use-case)
- `src/infrastructure/*`: DB/보안/메일/카탈로그 구현체
- `src/interfaces/http/*`: 라우트/컨트롤러/미들웨어
- `src/bootstrap/*`: 의존성 조립(container), 앱 생성
- `src/shared/*`: 공통 에러/검증/HTTP 유틸

## 모듈 담당

- `auth`: 회원가입/로그인/이메일 인증
- `session`: 진단 세션 시작/결과 저장
- `exercise`: 운동 카탈로그 조회
- `progress`: 기간별 요약 지표
- `selfRecord`: 체크리스트 저장/조회
- `records`: 진단 + 자가기록 통합 조회/추이

## 실행

```bash
cp .env.example .env
npm install
npm run db:setup:local
npm run migrate
npm start
```

## 주의

- 컨트롤러에서는 비즈니스 로직을 작성하지 않고 모듈 서비스만 호출합니다.
- DB 스키마 변경은 `src/infrastructure/db/schema.sql`에서만 관리합니다.
- SMTP, JWT, DB 경로는 `src/config/env.js`로만 주입합니다.
- 운영 서버에서는 `.env`에 `HOST=0.0.0.0`과 강한 `JWT_SECRET`를 반드시 설정합니다.
- `backend` 디렉터리만 복사해도 되지만, 서버에서 `npm install`, `npm run db:setup:local`, `npm run migrate`는 다시 실행해야 합니다.
