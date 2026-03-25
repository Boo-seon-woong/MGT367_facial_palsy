import '../../core/models/vision_models.dart';

abstract interface class FaceDetectorPort {
  Future<void> initialize();
  Future<DetectedFace?> detect(VisionFrame frame);
  void dispose();
}

abstract interface class LandmarkDetectorPort {
  Future<void> initialize();
  Future<List<LandmarkPoint>> detect(VisionFrame frame, DetectedFace face);
  void dispose();
}

abstract interface class MovementModelPort {
  Future<void> initialize();
  ClassificationResult classify(MovementFeatures features);
}
