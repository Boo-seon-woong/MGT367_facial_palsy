import '../../core/models/vision_models.dart';
import '../contracts/vision_ports.dart';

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
    final cheekExpansion = features.getValue('cheek_expansion');
    final symmetry = features.getValue('symmetry', fallback: 0.5);
    final hasFace = features.getValue('face_detected') > 0.5;

    ExerciseType exercise = ExerciseType.neutral;
    var confidence = hasFace ? 0.42 : 0.0;

    if (!hasFace) {
      return const ClassificationResult(exercise: ExerciseType.neutral, confidence: 0);
    }

    if (eyeClosure > 0.62) {
      exercise = ExerciseType.eyeClose;
      confidence = (0.55 + ((eyeClosure - 0.62) * 1.8)).clamp(0.0, 0.99).toDouble();
    } else if (cheekExpansion > 0.52 && mouthCurve < 0.55) {
      exercise = ExerciseType.cheekPuff;
      confidence = (0.52 + (cheekExpansion - 0.52) * 1.6)
          .clamp(0.0, 0.99)
          .toDouble();
    } else if (mouthCurve > 0.58) {
      exercise = ExerciseType.smile;
      confidence = (0.5 + (mouthCurve - 0.58) * 1.7 + (symmetry * 0.2))
          .clamp(0.0, 0.99)
          .toDouble();
    } else if (eyebrowElevation > 0.24) {
      exercise = ExerciseType.eyebrowRaise;
      confidence = (0.5 + eyebrowElevation * 1.2).clamp(0.0, 0.99).toDouble();
    }

    return ClassificationResult(exercise: exercise, confidence: confidence);
  }
}
