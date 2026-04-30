import '../../core/models/vision_models.dart';
import '../contracts/vision_ports.dart';

// SFGS 표정에 대해 임계값 기반 보조 분류를 수행. 임상 채점은 별도 누적기에서
// 이루어지므로 본 분류기의 결과는 사용자에게 "현재 어떤 표정으로 인식되는지" 시각
// 피드백을 제공하기 위한 용도.

class MovementClassifier implements MovementModelPort {
  MovementClassifier({this.windowSize = 30});

  final int windowSize;
  final List<MovementFeatures> _window = <MovementFeatures>[];

  @override
  Future<void> initialize() async {
    // 실제 TFLite 분류기 로드 위치.
  }

  @override
  ClassificationResult classify(MovementFeatures features) {
    _window.add(features);
    if (_window.length > windowSize) {
      _window.removeAt(0);
    }

    final eyeClosure = features.getValue('eye_closure_ratio');
    final eyebrowElevation = features.getValue('eyebrow_elevation');
    final mouthCurve = features.getValue('mouth_curve');
    final pucker = features.getValue('pucker_intensity');
    final upperLipLift = features.getValue('upper_lip_lift');
    final symmetry = features.getValue('symmetry', fallback: 0.5);
    final hasFace = features.getValue('face_detected') > 0.5;

    if (!hasFace) {
      return const ClassificationResult(
        exercise: ExerciseType.neutral,
        confidence: 0,
      );
    }

    ExerciseType exercise = ExerciseType.neutral;
    double confidence = 0.42;

    if (eyeClosure > 0.62) {
      exercise = ExerciseType.gentleEyeClosure;
      confidence = (0.55 + ((eyeClosure - 0.62) * 1.8)).clamp(0.0, 0.99).toDouble();
    } else if (pucker > 0.55 && mouthCurve < 0.45) {
      exercise = ExerciseType.lipPucker;
      confidence = (0.5 + (pucker - 0.55) * 1.6).clamp(0.0, 0.99).toDouble();
    } else if (upperLipLift > 0.55 && mouthCurve < 0.55) {
      exercise = ExerciseType.snarl;
      confidence = (0.5 + (upperLipLift - 0.55) * 1.6).clamp(0.0, 0.99).toDouble();
    } else if (mouthCurve > 0.58) {
      exercise = ExerciseType.openMouthSmile;
      confidence = (0.5 + (mouthCurve - 0.58) * 1.7 + (symmetry * 0.2))
          .clamp(0.0, 0.99)
          .toDouble();
    } else if (eyebrowElevation > 0.24) {
      exercise = ExerciseType.foreheadWrinkle;
      confidence = (0.5 + eyebrowElevation * 1.2).clamp(0.0, 0.99).toDouble();
    }

    return ClassificationResult(exercise: exercise, confidence: confidence);
  }
}
