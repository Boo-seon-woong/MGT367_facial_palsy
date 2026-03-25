import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/models/vision_models.dart';

class DiagnosisCameraOverlay extends StatelessWidget {
  const DiagnosisCameraOverlay({
    super.key,
    required this.output,
    this.activeTrackingKeys = const <String>{},
  });

  final PipelineOutput output;
  final Set<String> activeTrackingKeys;

  @override
  Widget build(BuildContext context) {
    final recognition = output.recognition;

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: CustomPaint(
            painter: _DiagnosisPainter(
              output: output,
              activeTrackingKeys: activeTrackingKeys,
            ),
          ),
        ),
        Positioned(
          top: 10,
          left: 10,
          right: 10,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Wrap(
                spacing: 10,
                runSpacing: 6,
                children: <Widget>[
                  _OverlayTag(label: 'Face', ok: recognition.hasFace),
                  _OverlayTag(label: 'Eyes', ok: recognition.hasEyes),
                  _OverlayTag(label: 'Nose', ok: recognition.hasNose),
                  _OverlayTag(label: 'Mouth', ok: recognition.hasMouth),
                  _OverlayTag(label: 'Brow', ok: recognition.hasBrow),
                  Text(
                    '${output.classification.exercise.label} ${(output.classification.confidence * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OverlayTag extends StatelessWidget {
  const _OverlayTag({required this.label, required this.ok});

  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: ok ? const Color(0xFF12B76A) : const Color(0xFFF04438),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(ok ? Icons.check_circle : Icons.cancel, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }
}

class _DiagnosisPainter extends CustomPainter {
  _DiagnosisPainter({
    required this.output,
    required this.activeTrackingKeys,
  });

  final PipelineOutput output;
  final Set<String> activeTrackingKeys;

  @override
  void paint(Canvas canvas, Size size) {
    final boxPaint = Paint()
      ..color = const Color(0xFF12B76A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;

    final mappedLeft = _translateX(output.faceBox.left, size);
    final mappedRight = _translateX(output.faceBox.right, size);
    final rect = Rect.fromLTRB(
      mappedLeft < mappedRight ? mappedLeft : mappedRight,
      _translateY(output.faceBox.top, size),
      mappedLeft < mappedRight ? mappedRight : mappedLeft,
      _translateY(output.faceBox.bottom, size),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      boxPaint,
    );

    final contourPointPaint = Paint()
      ..color = const Color(0xFF00E5FF)
      ..style = PaintingStyle.fill;
    final activeContourPaint = Paint()
      ..color = const Color(0xFFF04438)
      ..style = PaintingStyle.fill;

    for (final point in output.overlayLandmarks) {
      canvas.drawCircle(
        Offset(_translateX(point.x, size), _translateY(point.y, size)),
        1.8,
        contourPointPaint,
      );
    }

    for (final key in activeTrackingKeys) {
      final cluster = output.overlayClusters[key];
      if (cluster == null) {
        continue;
      }
      for (final point in cluster) {
        canvas.drawCircle(
          Offset(_translateX(point.x, size), _translateY(point.y, size)),
          2.8,
          activeContourPaint,
        );
      }
    }

    final trackedPointFill = Paint()
      ..color = const Color(0xFF22C55E)
      ..style = PaintingStyle.fill;
    final trackedPointStroke = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    output.trackedPoints.forEach((key, point) {
      final isActive = activeTrackingKeys.contains(key);
      final center = Offset(
        _translateX(point.x, size),
        _translateY(point.y, size),
      );
      trackedPointFill.color = isActive ? const Color(0xFFF04438) : const Color(0xFF22C55E);
      canvas.drawCircle(center, 4.6, trackedPointFill);
      canvas.drawCircle(center, 4.6, trackedPointStroke);
      _drawLabel(
        canvas,
        _labelForKey(key),
        center.translate(7, -7),
        isActive ? const Color(0xFFF04438) : const Color(0xFF22C55E),
      );
    });
  }

  void _drawLabel(Canvas canvas, String text, Offset origin, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, origin);
  }

  String _labelForKey(String key) {
    switch (key) {
      case 'left_eye':
        return 'L-Eye';
      case 'right_eye':
        return 'R-Eye';
      case 'nose':
        return 'Nose';
      case 'left_mouth':
        return 'L-Mouth';
      case 'right_mouth':
        return 'R-Mouth';
      case 'bottom_mouth':
        return 'Mouth';
      case 'left_brow':
        return 'L-Brow';
      case 'right_brow':
        return 'R-Brow';
      default:
        return key;
    }
  }

  double _translateX(double x, Size size) {
    final rotation = output.rotationDegrees % 360;
    final imageWidth = output.frameWidth.toDouble();
    final imageHeight = output.frameHeight.toDouble();
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final basis = isAndroid ? imageHeight : imageWidth;

    switch (rotation) {
      case 90:
        return x * size.width / basis;
      case 270:
        return size.width - (x * size.width / basis);
      case 0:
      case 180:
      default:
        final value = x * size.width / imageWidth;
        return output.isFrontCamera ? size.width - value : value;
    }
  }

  double _translateY(double y, Size size) {
    final rotation = output.rotationDegrees % 360;
    final imageWidth = output.frameWidth.toDouble();
    final imageHeight = output.frameHeight.toDouble();
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final basis = isAndroid ? imageWidth : imageHeight;

    switch (rotation) {
      case 90:
      case 270:
        return y * size.height / basis;
      case 0:
      case 180:
      default:
        return y * size.height / imageHeight;
    }
  }

  @override
  bool shouldRepaint(covariant _DiagnosisPainter oldDelegate) {
    return oldDelegate.output.timestampMs != output.timestampMs ||
        oldDelegate.activeTrackingKeys.length != activeTrackingKeys.length ||
        !oldDelegate.activeTrackingKeys.containsAll(activeTrackingKeys);
  }
}
