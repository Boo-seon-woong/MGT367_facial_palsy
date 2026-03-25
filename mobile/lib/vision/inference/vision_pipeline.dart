import '../../core/models/vision_models.dart';
import '../classifier/movement_classifier.dart';
import '../contracts/vision_ports.dart';
import '../face_detection/face_detector.dart';
import '../features/feature_extractor.dart';
import 'feedback_engine.dart';
import '../landmark/landmark_detector.dart';

class VisionPipeline {
  VisionPipeline({
    FaceDetectorPort? faceDetector,
    LandmarkDetectorPort? landmarkDetector,
    FeatureExtractor? featureExtractor,
    MovementModelPort? movementClassifier,
    FeedbackEngine? feedbackEngine,
  })  : _faceDetector = faceDetector ?? FaceDetector(),
        _landmarkDetector = landmarkDetector ?? LandmarkDetector(),
        _featureExtractor = featureExtractor ?? FeatureExtractor(),
        _movementClassifier = movementClassifier ?? MovementClassifier(),
        _feedbackEngine = feedbackEngine ?? FeedbackEngine();

  final FaceDetectorPort _faceDetector;
  final LandmarkDetectorPort _landmarkDetector;
  final FeatureExtractor _featureExtractor;
  final MovementModelPort _movementClassifier;
  final FeedbackEngine _feedbackEngine;

  Future<void> initialize() async {
    await _faceDetector.initialize();
    await _landmarkDetector.initialize();
    await _movementClassifier.initialize();
  }

  Future<PipelineOutput?> process(VisionFrame frame) async {
    final face = await _faceDetector.detect(frame);
    if (face == null) {
      return null;
    }

    final landmarks = await _landmarkDetector.detect(frame, face);
    final features = _featureExtractor.extract(
      face: face,
      landmarks: landmarks,
    );
    final trackedPoints = _collectTrackedPoints(face);
    final classification = _movementClassifier.classify(features);
    final feedback = _feedbackEngine.generate(classification, features);
    final overlayLandmarks = _sampleOverlayLandmarks(landmarks);
    final overlayClusters = _sampleOverlayClusters(face.overlayClusters);

    return PipelineOutput(
      timestampMs: frame.timestampMs,
      frameWidth: frame.width,
      frameHeight: frame.height,
      rotationDegrees: frame.rotationDegrees,
      isFrontCamera: frame.isFrontCamera,
      faceBox: face.box,
      recognition: face.recognition,
      overlayLandmarks: overlayLandmarks,
      overlayClusters: overlayClusters,
      trackedPoints: trackedPoints,
      classification: classification,
      features: features,
      feedback: feedback,
    );
  }

  Map<String, List<LandmarkPoint>> _sampleOverlayClusters(
    Map<String, List<LandmarkPoint>> clusters,
  ) {
    if (clusters.isEmpty) {
      return const <String, List<LandmarkPoint>>{};
    }

    final sampled = <String, List<LandmarkPoint>>{};
    for (final entry in clusters.entries) {
      sampled[entry.key] = _sampleLandmarkList(entry.value, maxPoints: 24);
    }
    return sampled;
  }

  Map<String, LandmarkPoint> _collectTrackedPoints(DetectedFace face) {
    final points = <String, LandmarkPoint>{};
    if (face.leftEye != null) {
      points['left_eye'] = face.leftEye!;
    }
    if (face.rightEye != null) {
      points['right_eye'] = face.rightEye!;
    }
    if (face.noseBase != null) {
      points['nose'] = face.noseBase!;
    }
    if (face.leftMouth != null) {
      points['left_mouth'] = face.leftMouth!;
    }
    if (face.rightMouth != null) {
      points['right_mouth'] = face.rightMouth!;
    }
    if (face.bottomMouth != null) {
      points['bottom_mouth'] = face.bottomMouth!;
    }
    if (face.leftBrow != null) {
      points['left_brow'] = face.leftBrow!;
    }
    if (face.rightBrow != null) {
      points['right_brow'] = face.rightBrow!;
    }
    return points;
  }

  List<LandmarkPoint> _sampleOverlayLandmarks(List<LandmarkPoint> landmarks) {
    return _sampleLandmarkList(landmarks, maxPoints: 120);
  }

  List<LandmarkPoint> _sampleLandmarkList(
    List<LandmarkPoint> landmarks, {
    required int maxPoints,
  }) {
    if (landmarks.isEmpty) {
      return const <LandmarkPoint>[];
    }

    if (landmarks.length <= maxPoints) {
      return landmarks;
    }
    final sampled = <LandmarkPoint>[];
    final stride = (landmarks.length / maxPoints).ceil();
    for (var index = 0; index < landmarks.length; index += stride) {
      sampled.add(landmarks[index]);
    }
    return sampled;
  }

  void dispose() {
    _faceDetector.dispose();
    _landmarkDetector.dispose();
  }
}
