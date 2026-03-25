import 'dart:math';

import '../../core/models/vision_models.dart';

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

    final eyebrowElevation = (leftEye != null &&
            rightEye != null &&
            leftBrow != null &&
            rightBrow != null)
        ? (((leftEye.y - leftBrow.y).abs() / faceHeight) +
                ((rightEye.y - rightBrow.y).abs() / faceHeight)) /
            2
        : 0.0;

    final anchor = face.noseBase ?? _centroid(landmarks);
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
    final symmetry = (1.0 - (mouthAsymmetry / 0.15)).clamp(0.0, 1.0).toDouble();

    final raw = <String, double>{
      'mouth_asymmetry': mouthAsymmetry,
      'mouth_open': mouthOpen.clamp(0.0, 1.0).toDouble(),
      'eye_closure_ratio': eyeClosureRatio,
      'eyebrow_elevation': eyebrowElevation.clamp(0.0, 1.0).toDouble(),
      'jaw_movement': jawMovement,
      'cheek_expansion': cheekExpansion,
      'mouth_curve': mouthCurve,
      'symmetry': symmetry,
      'face_detected': face.recognition.hasFace ? 1.0 : 0.0,
      'eyes_detected': face.recognition.hasEyes ? 1.0 : 0.0,
      'nose_detected': face.recognition.hasNose ? 1.0 : 0.0,
      'mouth_detected': face.recognition.hasMouth ? 1.0 : 0.0,
      'brow_detected': face.recognition.hasBrow ? 1.0 : 0.0,
    };

    for (var i = 0; i < 12; i++) {
      raw['derived_$i'] =
          ((mouthCurve * (i + 1) * 0.12) + (eyebrowElevation * 0.4))
              .clamp(0.0, 1.0)
              .toDouble();
    }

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
