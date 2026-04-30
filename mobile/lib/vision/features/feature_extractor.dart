import 'dart:math';

import '../../core/models/vision_models.dart';

// 안면마비 임상 평가에 필요한 좌우 분리 지표(Per-side metrics)를 추출.
// 추가된 임상 지표 (Sunnybrook/Emotrics 방식과 호환):
//   - brow_height_left/right            : 눈썹-눈 사이 거리 (정규화)
//   - palpebral_fissure_left/right       : 안검열 높이 (눈 개방 정도, 정규화)
//   - mouth_corner_y_left/right          : 코를 기준 입꼬리 수직 위치 (정규화)
//   - mouth_corner_x_left/right          : 입꼬리의 좌우 편위 (정규화)
//   - resting_eye_asymmetry              : 휴지기 안검열 좌우 차이
//   - resting_mouth_asymmetry            : 휴지기 입꼬리 수직 좌우 차이
//   - resting_cheek_asymmetry            : 휴지기 비순구(눈썹-입꼬리 라인) 좌우 차이
//   - smile_curve / pucker_protrusion    : 미소/오므림에 사용되는 입 곡률 변화
//
// 모든 값은 [0,1] 또는 정규화된 차이값(0..1). 임상 정량화는 스테이지 누적기에서 수행.

class FeatureExtractor {
  LandmarkPoint? _previousAnchor;

  MovementFeatures extract({
    required DetectedFace face,
    required List<LandmarkPoint> landmarks,
  }) {
    final faceWidth = max(face.box.width.abs(), 1.0);
    final faceHeight = max(face.box.height.abs(), 1.0);
    final faceDiagonal = sqrt(faceWidth * faceWidth + faceHeight * faceHeight);

    final leftMouth = face.leftMouth;
    final rightMouth = face.rightMouth;
    final bottomMouth = face.bottomMouth;
    final leftEye = face.leftEye;
    final rightEye = face.rightEye;
    final leftBrow = face.leftBrow;
    final rightBrow = face.rightBrow;
    final noseBase = face.noseBase;

    final mouthWidth = (leftMouth != null && rightMouth != null)
        ? (rightMouth.x - leftMouth.x).abs() / faceWidth
        : 0.0;
    final mouthAsymmetry = (leftMouth != null && rightMouth != null)
        ? (leftMouth.y - rightMouth.y).abs() / faceHeight
        : 0.0;
    final mouthOpen = (leftMouth != null && rightMouth != null && bottomMouth != null)
        ? ((bottomMouth.y - ((leftMouth.y + rightMouth.y) / 2)).abs() / faceHeight)
        : 0.0;

    final leftEyeProb = face.leftEyeOpenProbability;
    final rightEyeProb = face.rightEyeOpenProbability;
    final eyeClosureRatio = _eyeClosure(
      leftEyeProb: leftEyeProb,
      rightEyeProb: rightEyeProb,
      leftEye: leftEye,
      rightEye: rightEye,
      leftBrow: leftBrow,
      rightBrow: rightBrow,
      faceHeight: faceHeight,
    );

    // 좌우 분리 눈썹 높이 (정규화). 큰 값 = 눈썹 더 들림.
    final browHeightLeft = (leftEye != null && leftBrow != null)
        ? ((leftEye.y - leftBrow.y).abs() / faceHeight).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final browHeightRight = (rightEye != null && rightBrow != null)
        ? ((rightEye.y - rightBrow.y).abs() / faceHeight).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final eyebrowElevation = ((browHeightLeft + browHeightRight) / 2)
        .clamp(0.0, 1.0)
        .toDouble();

    // 안검열(palpebral fissure) 추정: MLKit eyeOpenProb이 있으면 그것을, 없으면 근사.
    final palpebralLeft = (leftEyeProb ?? _estimatePalpebral(
              eye: leftEye,
              brow: leftBrow,
              faceHeight: faceHeight,
            ))
        .clamp(0.0, 1.0)
        .toDouble();
    final palpebralRight = (rightEyeProb ?? _estimatePalpebral(
              eye: rightEye,
              brow: rightBrow,
              faceHeight: faceHeight,
            ))
        .clamp(0.0, 1.0)
        .toDouble();

    // 입꼬리 좌표 (코 기준, 얼굴크기 정규화).
    final mouthCornerYLeft =
        (leftMouth != null && noseBase != null) ? (leftMouth.y - noseBase.y) / faceHeight : 0.0;
    final mouthCornerYRight =
        (rightMouth != null && noseBase != null) ? (rightMouth.y - noseBase.y) / faceHeight : 0.0;
    final mouthCornerXLeft =
        (leftMouth != null && noseBase != null) ? (leftMouth.x - noseBase.x) / faceWidth : 0.0;
    final mouthCornerXRight =
        (rightMouth != null && noseBase != null) ? (rightMouth.x - noseBase.x) / faceWidth : 0.0;

    // 비순구 추정 — 눈-입꼬리 거리 좌우 비교 (Emotrics 비순구 metric의 단순 근사).
    final cheekLineLeft = (leftEye != null && leftMouth != null)
        ? sqrt(pow(leftEye.x - leftMouth.x, 2) + pow(leftEye.y - leftMouth.y, 2)) / faceDiagonal
        : 0.0;
    final cheekLineRight = (rightEye != null && rightMouth != null)
        ? sqrt(pow(rightEye.x - rightMouth.x, 2) + pow(rightEye.y - rightMouth.y, 2)) /
            faceDiagonal
        : 0.0;

    final restingMouthAsymmetry = (mouthCornerYLeft - mouthCornerYRight).abs();
    final restingEyeAsymmetry = (palpebralLeft - palpebralRight).abs();
    final restingCheekAsymmetry = (cheekLineLeft - cheekLineRight).abs();

    final anchor = noseBase ?? _centroid(landmarks);
    final jawMovement = anchor == null || _previousAnchor == null
        ? 0.0
        : (sqrt(
              pow(anchor.x - _previousAnchor!.x, 2) +
                  pow(anchor.y - _previousAnchor!.y, 2),
            ) /
            faceDiagonal)
            .clamp(0.0, 1.0)
            .toDouble();
    _previousAnchor = anchor;

    final mouthCurve = (face.smilingProbability ?? (mouthWidth * 1.25))
        .clamp(0.0, 1.0)
        .toDouble();
    final cheekExpansion = (mouthWidth * 1.2).clamp(0.0, 1.0).toDouble();

    // 입술 오므림(pucker): 입 너비가 작아지고 mouth_open이 줄어드는 패턴.
    final pucker = ((1.0 - mouthWidth) * 0.6 + (1.0 - mouthCurve) * 0.4)
        .clamp(0.0, 1.0)
        .toDouble();

    // 코주름(snarl): 윗입술-코 거리가 줄고 비순구 깊이가 강해지는 패턴 — 간단 근사.
    final upperLipLift = (noseBase != null && leftMouth != null && rightMouth != null)
        ? (1.0 -
                (((leftMouth.y + rightMouth.y) / 2 - noseBase.y).abs() / faceHeight) /
                    0.18)
            .clamp(0.0, 1.0)
            .toDouble()
        : 0.0;

    final symmetry = (1.0 - (mouthAsymmetry / 0.15)).clamp(0.0, 1.0).toDouble();

    final raw = <String, double>{
      // 기존(호환).
      'mouth_asymmetry': mouthAsymmetry,
      'mouth_open': mouthOpen.clamp(0.0, 1.0).toDouble(),
      'eye_closure_ratio': eyeClosureRatio,
      'eyebrow_elevation': eyebrowElevation,
      'jaw_movement': jawMovement,
      'cheek_expansion': cheekExpansion,
      'mouth_curve': mouthCurve,
      'symmetry': symmetry,
      'face_detected': face.recognition.hasFace ? 1.0 : 0.0,
      'eyes_detected': face.recognition.hasEyes ? 1.0 : 0.0,
      'nose_detected': face.recognition.hasNose ? 1.0 : 0.0,
      'mouth_detected': face.recognition.hasMouth ? 1.0 : 0.0,
      'brow_detected': face.recognition.hasBrow ? 1.0 : 0.0,

      // 임상용 좌우 분리 지표.
      'brow_height_left': browHeightLeft,
      'brow_height_right': browHeightRight,
      'palpebral_left': palpebralLeft,
      'palpebral_right': palpebralRight,
      'mouth_corner_y_left': mouthCornerYLeft,
      'mouth_corner_y_right': mouthCornerYRight,
      'mouth_corner_x_left': mouthCornerXLeft,
      'mouth_corner_x_right': mouthCornerXRight,
      'cheek_line_left': cheekLineLeft,
      'cheek_line_right': cheekLineRight,
      'resting_mouth_asymmetry': restingMouthAsymmetry,
      'resting_eye_asymmetry': restingEyeAsymmetry,
      'resting_cheek_asymmetry': restingCheekAsymmetry,
      'pucker_intensity': pucker,
      'upper_lip_lift': upperLipLift,
    };

    return MovementFeatures(raw);
  }

  double _eyeClosure({
    required double? leftEyeProb,
    required double? rightEyeProb,
    required LandmarkPoint? leftEye,
    required LandmarkPoint? rightEye,
    required LandmarkPoint? leftBrow,
    required LandmarkPoint? rightBrow,
    required double faceHeight,
  }) {
    if (leftEyeProb != null && rightEyeProb != null) {
      final open = ((leftEyeProb + rightEyeProb) / 2).clamp(0.0, 1.0);
      return (1.0 - open).clamp(0.0, 1.0).toDouble();
    }

    if (leftEye == null || rightEye == null || leftBrow == null || rightBrow == null) {
      return 0.5;
    }

    final leftGap = (leftEye.y - leftBrow.y).abs() / faceHeight;
    final rightGap = (rightEye.y - rightBrow.y).abs() / faceHeight;
    final normalized = ((leftGap + rightGap) / 2 / 0.18).clamp(0.0, 1.0);
    return (1.0 - normalized).clamp(0.0, 1.0).toDouble();
  }

  double _estimatePalpebral({
    required LandmarkPoint? eye,
    required LandmarkPoint? brow,
    required double faceHeight,
  }) {
    if (eye == null || brow == null) return 0.5;
    final gap = (eye.y - brow.y).abs() / faceHeight;
    return (gap / 0.18).clamp(0.0, 1.0).toDouble();
  }

  LandmarkPoint? _centroid(List<LandmarkPoint> points) {
    if (points.isEmpty) {
      return null;
    }
    double sumX = 0;
    double sumY = 0;
    for (final point in points) {
      sumX += point.x;
      sumY += point.y;
    }
    return LandmarkPoint(x: sumX / points.length, y: sumY / points.length, z: 0);
  }
}
