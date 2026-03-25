import 'dart:math';

import '../../core/models/vision_models.dart';
import '../contracts/vision_ports.dart';

class LandmarkDetector implements LandmarkDetectorPort {
  @override
  Future<void> initialize() async {}

  @override
  Future<List<LandmarkPoint>> detect(
    VisionFrame frame,
    DetectedFace face,
  ) async {
    if (face.overlayLandmarks.isNotEmpty) {
      return face.overlayLandmarks;
    }
    return _buildFallbackLandmarks(face.box);
  }

  List<LandmarkPoint> _buildFallbackLandmarks(FaceBox face) {
    const pointCount = 468;
    final centerX = (face.left + face.right) / 2;
    final centerY = (face.top + face.bottom) / 2;
    final radiusX = face.width / 2;
    final radiusY = face.height / 2;

    return List<LandmarkPoint>.generate(pointCount, (idx) {
      final angle = (idx / pointCount) * pi * 2;
      final layer = 1.0 - ((idx % 23) / 25.0);
      return LandmarkPoint(
        x: centerX + cos(angle) * radiusX * layer,
        y: centerY + sin(angle) * radiusY * layer,
        z: sin(angle * 2) * 0.02,
      );
    });
  }

  @override
  void dispose() {}
}
