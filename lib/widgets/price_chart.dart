import 'package:flutter/material.dart';

class PriceSparklineChart extends StatelessWidget {
  final List<double> data;
  final bool isPositive;
  final double height;

  const PriceSparklineChart({
    super.key,
    required this.data,
    required this.isPositive,
    this.height = 140,
  });

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text('Veri yok', style: TextStyle(color: Colors.white38)),
        ),
      );
    }

    final color = isPositive ? const Color(0xFF00E676) : const Color(0xFFFF5252);
    final minVal = data.reduce((a, b) => a < b ? a : b);
    final maxVal = data.reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'En Düşük: \$${minVal.toStringAsFixed(2)}',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
            Text(
              'En Yüksek: \$${maxVal.toStringAsFixed(2)}',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: height,
          child: CustomPaint(
            painter: _ChartPainter(
              points: data,
              lineColor: color,
              minVal: minVal,
              maxVal: maxVal,
            ),
          ),
        ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  final List<double> points;
  final Color lineColor;
  final double minVal;
  final double maxVal;

  _ChartPainter({
    required this.points,
    required this.lineColor,
    required this.minVal,
    required this.maxVal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    final range = maxVal - minVal;
    final effectiveRange = range == 0 ? 1.0 : range;

    final path = Path();
    final fillPath = Path();

    final stepX = size.width / (points.length - 1);

    for (int i = 0; i < points.length; i++) {
      final x = i * stepX;
      // Invert Y because canvas (0,0) is top-left
      final normalizedY = (points[i] - minVal) / effectiveRange;
      final y = size.height - (normalizedY * (size.height - 16)) - 8;

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    // Fill gradient
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withAlpha(90),
          lineColor.withAlpha(0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    canvas.drawPath(fillPath, fillPaint);

    // Stroke line
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, linePaint);

    // Latest price point dot
    final lastNormalizedY = (points.last - minVal) / effectiveRange;
    final lastY = size.height - (lastNormalizedY * (size.height - 16)) - 8;
    final lastX = size.width;

    final dotPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final dotGlow = Paint()
      ..color = lineColor.withAlpha(150)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(lastX, lastY), 5.5, dotGlow);
    canvas.drawCircle(Offset(lastX, lastY), 3.0, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) {
    return true;
  }
}
