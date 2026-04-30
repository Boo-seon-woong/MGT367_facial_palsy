import '../../core/models/vision_models.dart';

class FeedbackEngine {
  ExerciseFeedback generate(
    ClassificationResult classification,
    MovementFeatures features,
  ) {
    final mouthAsym = features.getValue('mouth_asymmetry');
    final motionAmplitude =
        (features.getValue('mouth_open') + features.getValue('jaw_movement'))
            .clamp(0.0, 1.0)
            .toDouble();
    final symmetry = (1.0 - (mouthAsym / 0.08)).clamp(0.0, 1.0).toDouble();
    final correctness =
        ((classification.confidence * 0.7) + (symmetry * 0.3))
            .clamp(0.0, 1.0)
            .toDouble();

    final leftActivation = (0.4 + features.getValue('mouth_curve') * 3)
        .clamp(0.0, 1.0)
        .toDouble();
    final rightActivation =
        (leftActivation - mouthAsym * 2.2).clamp(0.0, 1.0).toDouble();

    final message = _buildMessage(classification.exercise, symmetry, correctness);

    return ExerciseFeedback(
      symmetry: symmetry,
      motionAmplitude: motionAmplitude,
      correctness: correctness,
      leftActivation: leftActivation,
      rightActivation: rightActivation,
      message: message,
    );
  }

  String _buildMessage(
    ExerciseType exercise,
    double symmetry,
    double correctness,
  ) {
    if (symmetry < 0.45) {
      return '좌우 대칭이 떨어집니다. 약한 쪽에 의식적으로 힘을 더 주어 보세요.';
    }

    if (correctness < 0.55) {
      return '동작이 명확하지 않습니다. 천천히 1초 이상 유지해 주세요.';
    }

    switch (exercise) {
      case ExerciseType.openMouthSmile:
        return '미소 자세 양호. 좌우 입꼬리를 균등하게 들어주세요.';
      case ExerciseType.gentleEyeClosure:
        return '눈감기 안정적. 부드럽게 완전히 감아 1-2초 유지해 주세요.';
      case ExerciseType.foreheadWrinkle:
        return '이마 주름 양호. 이마(전두근) 운동 정도가 임상적으로 기록됩니다.';
      case ExerciseType.snarl:
        return '코주름 동작 양호. 비순구 깊이 변화가 측정됩니다.';
      case ExerciseType.lipPucker:
        return '입술 오므림 양호. 입술 중심을 모아 앞으로 내밀어 주세요.';
      case ExerciseType.neutral:
        return '휴지기 측정 중. 표정 없이 편안한 상태를 유지하세요.';
    }
  }
}
