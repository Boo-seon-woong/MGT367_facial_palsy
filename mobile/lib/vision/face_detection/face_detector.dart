import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart'
    as mlkit;

import '../../core/models/vision_models.dart';
import '../contracts/vision_ports.dart';

class FaceDetector implements FaceDetectorPort {
  FaceDetector({this.enableFallbackOnUnsupportedPlatform = true});

  final bool enableFallbackOnUnsupportedPlatform;
  mlkit.FaceDetector? _detector;

  @override
  Future<void> initialize() async {
    if (_supportsMlKit) {
      _detector = mlkit.FaceDetector(
        options: mlkit.FaceDetectorOptions(
          performanceMode: mlkit.FaceDetectorMode.accurate,
          enableContours: true,
          enableLandmarks: true,
          enableClassification: true,
        ),
      );
    }
  }

  @override
  Future<DetectedFace?> detect(VisionFrame frame) async {
    if (_detector != null) {
      final image = _toInputImage(frame);
      if (image == null) {
        return null;
      }

      final faces = await _detector!.processImage(image);
      if (faces.isEmpty) {
        return null;
      }

      faces.sort((a, b) {
        final areaA = a.boundingBox.width * a.boundingBox.height;
        final areaB = b.boundingBox.width * b.boundingBox.height;
        return areaB.compareTo(areaA);
      });

      final face = faces.first;
      final box = FaceBox(
        left: face.boundingBox.left,
        top: face.boundingBox.top,
        right: face.boundingBox.right,
        bottom: face.boundingBox.bottom,
      );

      final overlayLandmarks = _extractOverlayLandmarks(face);
      final overlayClusters = _extractOverlayClusters(face);
      final leftEye = _pointFromLandmark(face, mlkit.FaceLandmarkType.leftEye);
      final rightEye = _pointFromLandmark(face, mlkit.FaceLandmarkType.rightEye);
      final noseBase = _pointFromLandmark(face, mlkit.FaceLandmarkType.noseBase);
      final leftMouth = _pointFromLandmark(face, mlkit.FaceLandmarkType.leftMouth);
      final rightMouth = _pointFromLandmark(face, mlkit.FaceLandmarkType.rightMouth);
      final bottomMouth = _pointFromLandmark(face, mlkit.FaceLandmarkType.bottomMouth);
      final leftBrow = _contourCenter(
        face,
        const <mlkit.FaceContourType>[
          mlkit.FaceContourType.leftEyebrowTop,
          mlkit.FaceContourType.leftEyebrowBottom,
        ],
      );
      final rightBrow = _contourCenter(
        face,
        const <mlkit.FaceContourType>[
          mlkit.FaceContourType.rightEyebrowTop,
          mlkit.FaceContourType.rightEyebrowBottom,
        ],
      );
      final recognition = FaceRecognitionStatus(
        hasFace: true,
        hasEyes: _hasEyes(face),
        hasNose: _hasNose(face),
        hasMouth: _hasMouth(face),
        hasBrow: _hasBrows(face),
      );

      return DetectedFace(
        box: box,
        recognition: recognition,
        overlayLandmarks: overlayLandmarks,
        overlayClusters: overlayClusters,
        leftEye: leftEye,
        rightEye: rightEye,
        noseBase: noseBase,
        leftMouth: leftMouth,
        rightMouth: rightMouth,
        bottomMouth: bottomMouth,
        leftBrow: leftBrow,
        rightBrow: rightBrow,
        leftEyeOpenProbability: face.leftEyeOpenProbability,
        rightEyeOpenProbability: face.rightEyeOpenProbability,
        smilingProbability: face.smilingProbability,
      );
    }

    if (!enableFallbackOnUnsupportedPlatform) {
      return null;
    }

    final left = frame.width * 0.2;
    final top = frame.height * 0.18;
    final right = frame.width * 0.8;
    final bottom = frame.height * 0.85;
    final box = FaceBox(left: left, top: top, right: right, bottom: bottom);

    return DetectedFace(
      box: box,
      recognition: const FaceRecognitionStatus(
        hasFace: true,
        hasEyes: false,
        hasNose: false,
        hasMouth: false,
        hasBrow: false,
      ),
      overlayLandmarks: _fallbackOverlayPoints(box),
      overlayClusters: const <String, List<LandmarkPoint>>{},
      leftEyeOpenProbability: null,
      rightEyeOpenProbability: null,
      smilingProbability: null,
    );
  }

  mlkit.InputImage? _toInputImage(VisionFrame frame) {
    final rotation =
        mlkit.InputImageRotationValue.fromRawValue(frame.rotationDegrees);
    final formatRaw = frame.imageFormatRaw;
    final format =
        formatRaw == null ? null : mlkit.InputImageFormatValue.fromRawValue(formatRaw);

    if (rotation == null || format == null || frame.planes.isEmpty) {
      return null;
    }

    final metadata = mlkit.InputImageMetadata(
      size: Size(frame.width.toDouble(), frame.height.toDouble()),
      rotation: rotation,
      format: format,
      bytesPerRow: frame.planes.first.bytesPerRow,
    );

    return mlkit.InputImage.fromBytes(
      bytes: frame.bytes,
      metadata: metadata,
    );
  }

  List<LandmarkPoint> _extractOverlayLandmarks(mlkit.Face face) {
    final points = <LandmarkPoint>[];
    const targetContours = <mlkit.FaceContourType>[
      mlkit.FaceContourType.leftEye,
      mlkit.FaceContourType.rightEye,
      mlkit.FaceContourType.upperLipTop,
      mlkit.FaceContourType.lowerLipBottom,
      mlkit.FaceContourType.leftEyebrowTop,
      mlkit.FaceContourType.rightEyebrowTop,
      mlkit.FaceContourType.noseBridge,
      mlkit.FaceContourType.noseBottom,
    ];

    for (final type in targetContours) {
      final contour = face.contours[type];
      final contourPoints = contour?.points;
      if (contourPoints == null || contourPoints.isEmpty) {
        continue;
      }
      for (final point in contourPoints) {
        points.add(LandmarkPoint(
          x: point.x.toDouble(),
          y: point.y.toDouble(),
          z: 0,
        ));
      }
    }

    if (points.isNotEmpty) {
      return points;
    }

    // 최소한의 점이라도 찍히도록 landmark fallback.
    final landmarks = <mlkit.FaceLandmarkType>[
      mlkit.FaceLandmarkType.leftEye,
      mlkit.FaceLandmarkType.rightEye,
      mlkit.FaceLandmarkType.noseBase,
      mlkit.FaceLandmarkType.leftMouth,
      mlkit.FaceLandmarkType.rightMouth,
      mlkit.FaceLandmarkType.bottomMouth,
    ];

    for (final type in landmarks) {
      final point = face.landmarks[type]?.position;
      if (point == null) {
        continue;
      }
      points.add(LandmarkPoint(
        x: point.x.toDouble(),
        y: point.y.toDouble(),
        z: 0,
      ));
    }

    return points;
  }

  Map<String, List<LandmarkPoint>> _extractOverlayClusters(mlkit.Face face) {
    final clusters = <String, List<LandmarkPoint>>{};

    final leftBrow = _extractContourPoints(
      face,
      const <mlkit.FaceContourType>[
        mlkit.FaceContourType.leftEyebrowTop,
        mlkit.FaceContourType.leftEyebrowBottom,
      ],
    );
    if (leftBrow.isNotEmpty) {
      clusters['left_brow'] = leftBrow;
    }

    final rightBrow = _extractContourPoints(
      face,
      const <mlkit.FaceContourType>[
        mlkit.FaceContourType.rightEyebrowTop,
        mlkit.FaceContourType.rightEyebrowBottom,
      ],
    );
    if (rightBrow.isNotEmpty) {
      clusters['right_brow'] = rightBrow;
    }

    final lipPoints = _extractContourPoints(
      face,
      const <mlkit.FaceContourType>[
        mlkit.FaceContourType.upperLipTop,
        mlkit.FaceContourType.lowerLipBottom,
      ],
    );
    if (lipPoints.isNotEmpty) {
      final midpoint = lipPoints.map((point) => point.x).reduce((a, b) => a + b) / lipPoints.length;
      final leftMouth = lipPoints.where((point) => point.x <= midpoint).toList(growable: false);
      final rightMouth = lipPoints.where((point) => point.x >= midpoint).toList(growable: false);
      if (leftMouth.isNotEmpty) {
        clusters['left_mouth'] = leftMouth;
      }
      if (rightMouth.isNotEmpty) {
        clusters['right_mouth'] = rightMouth;
      }
    }

    return clusters;
  }

  List<LandmarkPoint> _extractContourPoints(
    mlkit.Face face,
    List<mlkit.FaceContourType> types,
  ) {
    final points = <LandmarkPoint>[];
    for (final type in types) {
      final contourPoints = face.contours[type]?.points;
      if (contourPoints == null || contourPoints.isEmpty) {
        continue;
      }
      for (final point in contourPoints) {
        points.add(
          LandmarkPoint(
            x: point.x.toDouble(),
            y: point.y.toDouble(),
            z: 0,
          ),
        );
      }
    }
    return points;
  }

  bool _hasEyes(mlkit.Face face) {
    final hasLeft = face.landmarks[mlkit.FaceLandmarkType.leftEye] != null ||
        _hasContour(face, mlkit.FaceContourType.leftEye);
    final hasRight = face.landmarks[mlkit.FaceLandmarkType.rightEye] != null ||
        _hasContour(face, mlkit.FaceContourType.rightEye);
    return hasLeft && hasRight;
  }

  bool _hasNose(mlkit.Face face) {
    return face.landmarks[mlkit.FaceLandmarkType.noseBase] != null ||
        _hasContour(face, mlkit.FaceContourType.noseBridge) ||
        _hasContour(face, mlkit.FaceContourType.noseBottom);
  }

  bool _hasMouth(mlkit.Face face) {
    return face.landmarks[mlkit.FaceLandmarkType.leftMouth] != null ||
        face.landmarks[mlkit.FaceLandmarkType.rightMouth] != null ||
        face.landmarks[mlkit.FaceLandmarkType.bottomMouth] != null ||
        _hasContour(face, mlkit.FaceContourType.upperLipTop) ||
        _hasContour(face, mlkit.FaceContourType.lowerLipBottom);
  }

  bool _hasBrows(mlkit.Face face) {
    final hasLeft = _hasContour(face, mlkit.FaceContourType.leftEyebrowTop) ||
        _hasContour(face, mlkit.FaceContourType.leftEyebrowBottom);
    final hasRight = _hasContour(face, mlkit.FaceContourType.rightEyebrowTop) ||
        _hasContour(face, mlkit.FaceContourType.rightEyebrowBottom);
    return hasLeft && hasRight;
  }

  bool _hasContour(mlkit.Face face, mlkit.FaceContourType type) {
    final points = face.contours[type]?.points;
    return points != null && points.isNotEmpty;
  }

  LandmarkPoint? _pointFromLandmark(
    mlkit.Face face,
    mlkit.FaceLandmarkType type,
  ) {
    final point = face.landmarks[type]?.position;
    if (point == null) {
      return null;
    }
    return LandmarkPoint(
      x: point.x.toDouble(),
      y: point.y.toDouble(),
      z: 0,
    );
  }

  LandmarkPoint? _contourCenter(
    mlkit.Face face,
    List<mlkit.FaceContourType> types,
  ) {
    double sumX = 0;
    double sumY = 0;
    int count = 0;
    for (final type in types) {
      final points = face.contours[type]?.points;
      if (points == null || points.isEmpty) {
        continue;
      }
      for (final point in points) {
        sumX += point.x.toDouble();
        sumY += point.y.toDouble();
        count += 1;
      }
    }
    if (count == 0) {
      return null;
    }
    return LandmarkPoint(x: sumX / count, y: sumY / count, z: 0);
  }

  List<LandmarkPoint> _fallbackOverlayPoints(FaceBox box) {
    const pointCount = 32;
    final centerX = (box.left + box.right) / 2;
    final centerY = (box.top + box.bottom) / 2;
    final radiusX = box.width / 2;
    final radiusY = box.height / 2;

    return List<LandmarkPoint>.generate(pointCount, (index) {
      final angle = (index / pointCount) * math.pi * 2;
      return LandmarkPoint(
        x: centerX + math.cos(angle) * radiusX * 0.86,
        y: centerY + math.sin(angle) * radiusY * 0.86,
        z: 0,
      );
    });
  }

  bool get _supportsMlKit =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void dispose() {
    _detector?.close();
  }
}
