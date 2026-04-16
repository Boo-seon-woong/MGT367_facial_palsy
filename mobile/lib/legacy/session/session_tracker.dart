import 'dart:math';

import '../../core/models/vision_models.dart';

class SessionTracker {
  final List<SessionResult> _results = <SessionResult>[];
  String? _sessionId;

  String? get sessionId => _sessionId;
  List<SessionResult> get results => List<SessionResult>.unmodifiable(_results);

  void startSession() {
    _sessionId = _generateSessionId();
    _results.clear();
  }

  void stopSession() {
    _sessionId = null;
  }

  void addPipelineOutput(PipelineOutput output) {
    _results.add(
      SessionResult(
        timestampMs: output.timestampMs,
        exercise: output.classification.exercise,
        score: output.feedback.correctness,
        symmetry: output.feedback.symmetry,
        confidence: output.classification.confidence,
      ),
    );
  }

  Map<String, dynamic> toResultPayload(
    PipelineOutput output, {
    String? remoteSessionId,
  }) {
    return <String, dynamic>{
      'session_id': remoteSessionId ?? _sessionId,
      'exercise': output.classification.exercise.apiName,
      'score': output.feedback.correctness,
      'symmetry': output.feedback.symmetry,
      'confidence': output.classification.confidence,
      'motion_amplitude': output.feedback.motionAmplitude,
      'left_activation': output.feedback.leftActivation,
      'right_activation': output.feedback.rightActivation,
      'timestamp': output.timestampMs,
    };
  }

  String _generateSessionId() {
    final rand = Random().nextInt(999999).toString().padLeft(6, '0');
    return 'local-${DateTime.now().millisecondsSinceEpoch}-$rand';
  }
}
