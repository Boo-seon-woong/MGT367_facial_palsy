# Mobile (책임 분리 구조)

## 구조

- `lib/features/auth`: 인증 흐름 코디네이터
- `lib/features/diagnosis`: 카메라/진단 세션 코디네이터
- `lib/features/records`: 자가기록/이력/추이 코디네이터
- `lib/state/app_controller.dart`: UI 호환 파사드 (조합만 담당)
- `lib/vision/contracts`: 비전 포트 인터페이스
- `lib/vision/*`: 비전 구현체(얼굴검출/랜드마크/분류/피드백)

## 모델 교체 지점

`lib/vision/contracts/vision_ports.dart`의 인터페이스를 구현하면 교체됩니다.

- `FaceDetectorPort`
- `LandmarkDetectorPort`
- `MovementModelPort`

예: 새로운 얼굴인식 모델을 붙일 때는 `MovementModelPort` 구현체를 만들고 `VisionPipeline` 생성자에 주입하면 UI/상태/네트워크 코드는 수정하지 않습니다.

## 실행

```bash
flutter pub get
flutter run -d linux
```

## 서버 모드

앱의 기본 빌드는 `SERVER_MODE=off`이며, 이 상태에서는 로그인/회원가입 화면 없이 로컬 모드로 바로 진입합니다. 인증 토큰이 없으므로 진단/자가기록은 기기 로컬 저장소에 저장되고 원격 동기화는 수행하지 않습니다.

서버 인증 기능을 켜야 할 때만 빌드 옵션을 지정합니다.

```bash
flutter run --dart-define=SERVER_MODE=on
flutter build apk --release --dart-define=SERVER_MODE=on
```
