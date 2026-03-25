import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/models/app_models.dart';

class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.points});

  final List<TrendPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const Center(child: Text('추이 데이터가 없습니다.'));
    }

    return CustomPaint(
      size: const Size(double.infinity, 220),
      painter: _TrendChartPainter(points: points),
      child: const SizedBox(height: 220),
    );
  }
}

class _TrendChartPainter extends CustomPainter {
  _TrendChartPainter({required this.points});

  final List<TrendPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPadding = 24.0;
    const topPadding = 24.0;
    const bottomPadding = 28.0;
    final chartWidth = size.width - leftPadding - 12;
    final chartHeight = size.height - topPadding - bottomPadding;

    final axisPaint = Paint()
      ..color = const Color(0xFF98A2B3)
      ..strokeWidth = 1;

    canvas.drawLine(
      Offset(leftPadding, topPadding),
      Offset(leftPadding, topPadding + chartHeight),
      axisPaint,
    );
    canvas.drawLine(
      Offset(leftPadding, topPadding + chartHeight),
      Offset(leftPadding + chartWidth, topPadding + chartHeight),
      axisPaint,
    );

    final diagnosisPath = Path();
    final selfPath = Path();

    for (var i = 0; i < points.length; i++) {
      final x = leftPadding + (i / max(points.length - 1, 1)) * chartWidth;

      final diagnosisY = topPadding + (1 - points[i].diagnosisScore.clamp(0.0, 1.0)) * chartHeight;
      final selfY = topPadding + (1 - points[i].selfCareScore.clamp(0.0, 1.0)) * chartHeight;

      if (i == 0) {
        diagnosisPath.moveTo(x, diagnosisY);
        selfPath.moveTo(x, selfY);
      } else {
        diagnosisPath.lineTo(x, diagnosisY);
        selfPath.lineTo(x, selfY);
      }

      final label = points[i].dateKey.substring(5);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(color: Color(0xFF667085), fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, topPadding + chartHeight + 8));
    }

    final diagnosisPaint = Paint()
      ..color = const Color(0xFF008A73)
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke;

    final selfPaint = Paint()
      ..color = const Color(0xFFE26D5A)
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke;

    canvas.drawPath(diagnosisPath, diagnosisPaint);
    canvas.drawPath(selfPath, selfPaint);

    _drawLegend(canvas, const Offset(24, 4), const Color(0xFF008A73), '얼굴 진단 점수');
    _drawLegend(canvas, const Offset(140, 4), const Color(0xFFE26D5A), '자가기록 점수');
  }

  void _drawLegend(Canvas canvas, Offset offset, Color color, String text) {
    final dot = Paint()..color = color;
    canvas.drawCircle(offset, 4.5, dot);

    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(color: Color(0xFF344054), fontSize: 11),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    tp.paint(canvas, Offset(offset.dx + 8, offset.dy - 7));
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}
