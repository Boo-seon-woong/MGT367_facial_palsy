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
      return 'Right facial activation insufficient. Increase right-side effort.';
    }

    if (correctness < 0.55) {
      return 'Movement detected but unclear. Slow down and hold for 1 second.';
    }

    switch (exercise) {
      case ExerciseType.smile:
        return 'Good smile posture. Keep both corners lifted evenly.';
      case ExerciseType.eyeClose:
        return 'Eye close is stable. Try full closure for a longer hold.';
      case ExerciseType.eyebrowRaise:
        return 'Eyebrow raise looks good. Avoid forehead overcompensation.';
      case ExerciseType.cheekPuff:
        return 'Cheek puff is strong. Maintain pressure symmetrically.';
      case ExerciseType.neutral:
        return 'Neutral state. Start the next guided movement.';
    }
  }
}
