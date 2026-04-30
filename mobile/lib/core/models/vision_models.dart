import 'dart:typed_data';

// Sunnybrook 프로토콜에 맞춰 정의한 표정 종류.
// `neutral` 은 휴지기/미감지 상태에 대응.
enum ExerciseType {
  neutral,
  foreheadWrinkle,
  gentleEyeClosure,
  openMouthSmile,
  snarl,
  lipPucker,
}

extension ExerciseTypeX on ExerciseType {
  String get apiName {
    switch (this) {
      case ExerciseType.neutral:
        return 'resting_baseline';
      case ExerciseType.foreheadWrinkle:
        return 'forehead_wrinkle';
      case ExerciseType.gentleEyeClosure:
        return 'gentle_eye_closure';
      case ExerciseType.openMouthSmile:
        return 'open_mouth_smile';
      case ExerciseType.snarl:
        return 'snarl';
      case ExerciseType.lipPucker:
        return 'lip_pucker';
    }
  }

  String get label {
    switch (this) {
      case ExerciseType.neutral:
        return '휴지기';
      case ExerciseType.foreheadWrinkle:
        return '이마 주름잡기';
      case ExerciseType.gentleEyeClosure:
        return '가벼운 눈감기';
      case ExerciseType.openMouthSmile:
        return '입벌리고 미소';
      case ExerciseType.snarl:
        return '코주름/윗니 보이기';
      case ExerciseType.lipPucker:
        return '입술 오므리기';
    }
  }
}

ExerciseType exerciseTypeFromApiName(String name) {
  switch (name) {
    case 'forehead_wrinkle':
    case 'eyebrow_raise': // 구버전 호환
      return ExerciseType.foreheadWrinkle;
    case 'gentle_eye_closure':
    case 'eye_close': // 구버전 호환
      return ExerciseType.gentleEyeClosure;
    case 'open_mouth_smile':
    case 'smile': // 구버전 호환
      return ExerciseType.openMouthSmile;
    case 'snarl':
    case 'cheek_puff': // 구버전 호환
      return ExerciseType.snarl;
    case 'lip_pucker':
      return ExerciseType.lipPucker;
    case 'resting_baseline':
    case 'neutral':
    default:
      return ExerciseType.neutral;
  }
}

class VisionFrame {
  const VisionFrame({
    required this.bytes,
    required this.width,
    required this.height,
    required this.timestampMs,
    this.rotationDegrees = 0,
    this.imageFormatRaw,
    this.planes = const <VisionPlane>[],
    this.isFrontCamera = false,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final int timestampMs;
  final int rotationDegrees;
  final int? imageFormatRaw;
  final List<VisionPlane> planes;
  final bool isFrontCamera;
}

class FaceBox {
  const FaceBox({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
}

class FaceRecognitionStatus {
  const FaceRecognitionStatus({
    required this.hasFace,
    required this.hasEyes,
    required this.hasNose,
    required this.hasMouth,
    required this.hasBrow,
  });

  final bool hasFace;
  final bool hasEyes;
  final bool hasNose;
  final bool hasMouth;
  final bool hasBrow;
}

class VisionPlane {
  const VisionPlane({
    required this.bytes,
    required this.bytesPerRow,
  });

  final Uint8List bytes;
  final int bytesPerRow;
}

class DetectedFace {
  const DetectedFace({
    required this.box,
    required this.recognition,
    required this.overlayLandmarks,
    this.overlayClusters = const <String, List<LandmarkPoint>>{},
    this.leftEye,
    this.rightEye,
    this.noseBase,
    this.leftMouth,
    this.rightMouth,
    this.bottomMouth,
    this.leftBrow,
    this.rightBrow,
    this.leftEyeOpenProbability,
    this.rightEyeOpenProbability,
    this.smilingProbability,
  });

  final FaceBox box;
  final FaceRecognitionStatus recognition;
  final List<LandmarkPoint> overlayLandmarks;
  final Map<String, List<LandmarkPoint>> overlayClusters;
  final LandmarkPoint? leftEye;
  final LandmarkPoint? rightEye;
  final LandmarkPoint? noseBase;
  final LandmarkPoint? leftMouth;
  final LandmarkPoint? rightMouth;
  final LandmarkPoint? bottomMouth;
  final LandmarkPoint? leftBrow;
  final LandmarkPoint? rightBrow;
  final double? leftEyeOpenProbability;
  final double? rightEyeOpenProbability;
  final double? smilingProbability;
}

class LandmarkPoint {
  const LandmarkPoint({required this.x, required this.y, required this.z});

  final double x;
  final double y;
  final double z;
}

class MovementFeatures {
  const MovementFeatures(this.values);

  final Map<String, double> values;

  double getValue(String key, {double fallback = 0.0}) =>
      values[key] ?? fallback;
}

class ClassificationResult {
  const ClassificationResult({required this.exercise, required this.confidence});

  final ExerciseType exercise;
  final double confidence;
}

class ExerciseFeedback {
  const ExerciseFeedback({
    required this.symmetry,
    required this.motionAmplitude,
    required this.correctness,
    required this.leftActivation,
    required this.rightActivation,
    required this.message,
  });

  final double symmetry;
  final double motionAmplitude;
  final double correctness;
  final double leftActivation;
  final double rightActivation;
  final String message;
}

class PipelineOutput {
  const PipelineOutput({
    required this.timestampMs,
    required this.frameWidth,
    required this.frameHeight,
    required this.rotationDegrees,
    required this.isFrontCamera,
    required this.faceBox,
    required this.recognition,
    required this.overlayLandmarks,
    required this.overlayClusters,
    required this.trackedPoints,
    required this.classification,
    required this.features,
    required this.feedback,
  });

  final int timestampMs;
  final int frameWidth;
  final int frameHeight;
  final int rotationDegrees;
  final bool isFrontCamera;
  final FaceBox faceBox;
  final FaceRecognitionStatus recognition;
  final List<LandmarkPoint> overlayLandmarks;
  final Map<String, List<LandmarkPoint>> overlayClusters;
  final Map<String, LandmarkPoint> trackedPoints;
  final ClassificationResult classification;
  final MovementFeatures features;
  final ExerciseFeedback feedback;
}

class DiagnosisStageCapture {
  const DiagnosisStageCapture({
    required this.id,
    required this.label,
    required this.outputs,
  });

  final String id;
  final String label;
  final List<PipelineOutput> outputs;
}

class SessionResult {
  const SessionResult({
    required this.timestampMs,
    required this.exercise,
    required this.score,
    required this.symmetry,
    required this.confidence,
  });

  final int timestampMs;
  final ExerciseType exercise;
  final double score;
  final double symmetry;
  final double confidence;
}
