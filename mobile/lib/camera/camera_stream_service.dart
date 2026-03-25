import 'dart:math';
import 'dart:typed_data';

import '../core/models/vision_models.dart';

class CameraStreamService {
  CameraStreamService({this.width = 128, this.height = 128})
      : _random = Random(42);

  final int width;
  final int height;
  final Random _random;
  int _tick = 0;

  VisionFrame nextMockFrame({int? width, int? height}) {
    final safeWidth = (width ?? this.width).clamp(64, 1920).toInt();
    final safeHeight = (height ?? this.height).clamp(64, 1920).toInt();
    final pixels = Uint8List(safeWidth * safeHeight);
    for (var i = 0; i < pixels.length; i++) {
      pixels[i] = (_random.nextInt(30) + (_tick % 220)).clamp(0, 255).toInt();
    }

    _tick += 1;
    return VisionFrame(
      bytes: pixels,
      width: safeWidth,
      height: safeHeight,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    );
  }
}
