import 'package:flutter/material.dart';

/// Shared visual tokens and stage frame matching `02._onboarding_slide_1`
/// through `04._onboarding_slide_3`.
abstract final class OnboardingTokens {
  static const Color s0 = Color(0xFF0A0B0D);
  static const Color s1 = Color(0xFF121417);
  static const Color s2 = Color(0xFF181B20);
  static const Color s3 = Color(0xFF20242B);
  static const Color s4 = Color(0xFF2D323B);

  static const Color hairline = Color(0x14FFFFFF); // rgba(255,255,255,.08)
  static const Color bevel = Color(0x24FFFFFF); // rgba(255,255,255,.14)
  static const Color topBevel = Color(0x0FFFFFFF); // rgba(255,255,255,.06)

  static const Color tp = Color(0xFFF4F5F7);
  static const Color ts = Color(0xFF9CA3AF);
  static const Color tt = Color(0xFF6B7280);

  static const Color y500 = Color(0xFFF5C400);
  static const Color y400 = Color(0xFFFFD226);
  static const Color y600 = Color(0xFFD4A900);

  static const Color crit = Color(0xFFFF5A4E);
  static const Color critText = Color(0xFFFF7B72);
  static const Color ok = Color(0xFF3DBE7A);

  static const Curve ease = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve std = Cubic(0.2, 0.0, 0.0, 1.0);
}

/// Framed `.art` stage container with subtle 28px grid lines, accent spotlight,
/// and optional corner registration crosshairs.
class OnboardingArtStage extends StatelessWidget {
  const OnboardingArtStage({
    super.key,
    required this.spotlightColor,
    required this.spotlightAlignment,
    required this.child,
    this.gridAlpha = 0.03,
    this.showCrosshairs = false,
    this.padding = const EdgeInsets.all(14),
  });

  final Color spotlightColor;
  final Alignment spotlightAlignment;
  final Widget child;
  final double gridAlpha;
  final bool showCrosshairs;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      decoration: BoxDecoration(
        color: OnboardingTokens.s1,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: OnboardingTokens.hairline),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned.fill(
              child: CustomPaint(
                painter: _ArtGridPainter(
                  gridColor: Colors.white.withValues(alpha: gridAlpha),
                  spotlightColor: spotlightColor,
                  spotlightAlignment: spotlightAlignment,
                ),
              ),
            ),
            // Subtle top inner bevel highlight
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 1,
              child: Container(color: OnboardingTokens.topBevel),
            ),
            if (showCrosshairs) ...const <Widget>[
              Positioned(top: 12, left: 12, child: _CrosshairMark()),
              Positioned(top: 12, right: 12, child: _CrosshairMark()),
              Positioned(bottom: 12, left: 12, child: _CrosshairMark()),
              Positioned(bottom: 12, right: 12, child: _CrosshairMark()),
            ],
            Padding(
              padding: padding,
              child: Center(child: child),
            ),
          ],
        ),
      ),
    );
  }
}

class _CrosshairMark extends StatelessWidget {
  const _CrosshairMark();

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.35,
      child: SizedBox(
        width: 10,
        height: 10,
        child: Stack(
          children: <Widget>[
            Positioned(
              left: 4.5,
              top: 0,
              bottom: 0,
              width: 1,
              child: Container(color: OnboardingTokens.ts),
            ),
            Positioned(
              top: 4.5,
              left: 0,
              right: 0,
              height: 1,
              child: Container(color: OnboardingTokens.ts),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArtGridPainter extends CustomPainter {
  const _ArtGridPainter({
    required this.gridColor,
    required this.spotlightColor,
    required this.spotlightAlignment,
  });

  final Color gridColor;
  final Color spotlightColor;
  final Alignment spotlightAlignment;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    const step = 28.0;
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    final startX = (size.width / 2) % step;
    final startY = (size.height / 2) % step;
    for (double x = startX; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = startY; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final rect = Offset.zero & size;
    final spotlightPaint = Paint()
      ..shader = RadialGradient(
        center: spotlightAlignment,
        radius: 0.68,
        colors: <Color>[spotlightColor, spotlightColor.withValues(alpha: 0)],
      ).createShader(rect);
    canvas.drawRect(rect, spotlightPaint);
  }

  @override
  bool shouldRepaint(covariant _ArtGridPainter oldDelegate) {
    return oldDelegate.gridColor != gridColor ||
        oldDelegate.spotlightColor != spotlightColor ||
        oldDelegate.spotlightAlignment != spotlightAlignment;
  }
}
