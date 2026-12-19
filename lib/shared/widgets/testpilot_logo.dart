import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Signature quartered crash-test target circle motif for TestPilot.
class TestPilotLogo extends StatelessWidget {
  const TestPilotLogo({
    super.key,
    this.size = 28,
    this.color = AppColors.yellow500,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TestPilotTargetPainter(color: color),
      ),
    );
  }
}

class _TestPilotTargetPainter extends CustomPainter {
  const _TestPilotTargetPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * (40 / 96);
    final strokeWidth = size.width * (8 / 96);

    final ringPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius, ringPaint);

    final rect = Rect.fromCircle(center: center, radius: radius);
    // Top-right quadrant (-pi/2 to 0)
    canvas.drawArc(rect, -math.pi / 2, math.pi / 2, true, fillPaint);
    // Bottom-left quadrant (pi/2 to pi)
    canvas.drawArc(rect, math.pi / 2, math.pi / 2, true, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _TestPilotTargetPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Thin black-and-yellow diagonal hazard stripe accent used sparingly on
/// critical crash states.
class HazardStripeBar extends StatelessWidget {
  const HazardStripeBar({
    super.key,
    this.height = 6,
    this.borderRadius = BorderRadius.zero,
  });

  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _HazardStripePainter()),
      ),
    );
  }
}

class _HazardStripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = AppColors.surface0;
    final stripePaint = Paint()..color = AppColors.yellow500;
    canvas.drawRect(Offset.zero & size, bgPaint);

    const stripeWidth = 10.0;
    final total = size.width + size.height * 2;
    for (double x = -size.height; x < total; x += stripeWidth * 2) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + stripeWidth, size.height)
        ..lineTo(x + stripeWidth + size.height, 0)
        ..lineTo(x + size.height, 0)
        ..close();
      canvas.drawPath(path, stripePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
