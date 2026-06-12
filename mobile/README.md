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

## 멀티 플랫폼 빌드 (Android + iOS)

Flutter는 플랫폼별 네이티브 산출물을 만들기 때문에 "하나의 파일로 양쪽 호환"은 불가능합니다.
대신 동일한 소스에서 플랫폼별 산출물을 생성합니다.

지원 플랫폼: Android (`android/`), iOS (`ios/`).
최소 OS: Android `minSdk = flutter.minSdkVersion`(현 SDK 기준 21), iOS 15.5
(google_mlkit_face_detection 0.13.x 요구사항).

### Android 산출물 — Linux / macOS / Windows 어디서나

```bash
flutter pub get
flutter build apk --release           # build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle --release     # build/app/outputs/bundle/release/app-release.aab (Play Store)
```

`SERVER_MODE=on`이 필요하면 위 두 명령에 `--dart-define=SERVER_MODE=on`을 덧붙입니다.

### iOS 산출물 — macOS + Xcode 전용

iOS `.ipa`는 Apple toolchain(Xcode, CocoaPods)이 macOS에서만 동작하므로 Linux/WSL에서는 빌드할 수 없습니다.
macOS에서는 다음 순서로 진행합니다.

```bash
# 1) 사전 준비 (1회)
sudo gem install cocoapods            # 또는 brew install cocoapods
xcodebuild -version                   # Xcode 15+ 권장

# 2) 의존성 설치
flutter pub get
cd ios && pod install && cd ..

# 3-a) 코드 사이닝 없이 빌드 (시뮬레이터/사내 배포 .app)
flutter build ios --release --no-codesign

# 3-b) 자체 사이닝 + IPA (App Store / TestFlight / Ad-Hoc)
flutter build ipa --release \
  --export-options-plist=ios/ExportOptions.plist
# 산출물: build/ios/ipa/face_rehab_mobile.ipa
```

Xcode에서 한 번은 `ios/Runner.xcworkspace`를 열어
**Signing & Capabilities**에서 Team과 Bundle Identifier
(기본 `com.example.faceRehabMobile`)를 본인 계정 값으로 바꿔야 합니다.
번들 ID를 바꾸면 Android의 `applicationId`(`android/app/build.gradle.kts`)도
동일하게 맞추는 편이 일관성 관리에 좋습니다.

### iOS Info.plist 권한

`ios/Runner/Info.plist`에 다음 권한 설명이 포함되어 있습니다.

- `NSCameraUsageDescription`  — 안면 표정 촬영
- `NSMicrophoneUsageDescription` — `camera` 플러그인이 함께 요구
- `NSPhotoLibraryUsageDescription` — 결과 이미지 저장(선택 기능 대비)
- `NSAppTransportSecurity > NSAllowsArbitraryLoads = true` — 사내 HTTP 백엔드 호환

운영 배포 시 ATS는 백엔드를 HTTPS로 전환한 뒤 false로 되돌리는 것을 권장합니다.

### CI에서 iOS 빌드하기 (참고)

Linux/WSL 환경에서 .ipa가 필요하면 macOS 러너를 사용하는 CI를 권장합니다.

- GitHub Actions: `runs-on: macos-14` + `subosito/flutter-action@v2`
- Codemagic / Bitrise: 무료 macOS 빌드 머신 지원
