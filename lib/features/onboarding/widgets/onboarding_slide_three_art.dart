import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'onboarding_theme.dart';

/// 04._onboarding_slide_3 — Air-gapped vault composition with marching green
/// dashed perimeter, phone card, spinning orbital AI emblem, pulsing ring, and
/// docked boundary tags.
class OnboardingSlideThreeArt extends StatefulWidget {
  const OnboardingSlideThreeArt({super.key});

  @override
  State<OnboardingSlideThreeArt> createState() =>
      _OnboardingSlideThreeArtState();
}

class _OnboardingSlideThreeArtState extends State<OnboardingSlideThreeArt>
    with TickerProviderStateMixin {
  static const int _entranceTotalMs = 1280;

  late final AnimationController _entranceController;
  late final AnimationController _marchController;
  late final AnimationController _spinController;
  late final AnimationController _pulseController;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _entranceTotalMs),
    );
    _marchController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    );
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion || Get.testMode) {
      _entranceController.value = 1.0;
      _marchController.value = 0.0;
      _spinController.value = 0.0;
      _pulseController.value = 0.0;
    } else {
      _entranceController.forward();
      _marchController.repeat();
      _spinController.repeat();
      _pulseController.repeat();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _marchController.dispose();
    _spinController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Animation<double> _interval(int startMs, int endMs) {
    return CurvedAnimation(
      parent: _entranceController,
      curve: Interval(
        startMs / _entranceTotalMs,
        endMs / _entranceTotalMs,
        curve: OnboardingTokens.ease,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cardAnim = _interval(0, 600);
    final bndAnim = _interval(120, 920);
    final tag1Anim = _interval(320, 920);
    final tag2Anim = _interval(500, 1100);
    final tag3Anim = _interval(680, 1280);

    return OnboardingArtStage(
      spotlightColor: OnboardingTokens.ok.withValues(alpha: 0.08),
      spotlightAlignment: Alignment.center,
      gridAlpha: 0.03,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 300,
          height: 344,
          child: AnimatedBuilder(
            animation: Listenable.merge(<Listenable>[
              _entranceController,
              _marchController,
              _spinController,
              _pulseController,
            ]),
            builder: (BuildContext context, Widget? child) {
              return Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  // Dashed green perimeter boundary (228 x 324 centered)
                  Positioned(
                    left: 36,
                    top: 10,
                    width: 228,
                    height: 324,
                    child: Opacity(
                      opacity: bndAnim.value,
                      child: Transform.scale(
                        scale: 0.92 + 0.08 * bndAnim.value,
                        child: CustomPaint(
                          painter: _MarchingBoundaryPainter(
                            phase: _marchController.value,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Top perimeter badge
                  Positioned(
                    top: 2,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: OnboardingTokens.s1,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: OnboardingTokens.ok.withValues(alpha: 0.35),
                          ),
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x73000000),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          'AIR-GAPPED · 0 B SENT',
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 9.5 * 0.08,
                            color: OnboardingTokens.ok,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Inner phone vault card (186 x 286 centered)
                  Positioned(
                    left: 57,
                    top: 29,
                    width: 186,
                    height: 286,
                    child: Opacity(
                      opacity: cardAnim.value,
                      child: Transform.translate(
                        offset: Offset(0, 18 * (1 - cardAnim.value)),
                        child: Transform.scale(
                          scale: 0.96 + 0.04 * cardAnim.value,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Color(0xFF1F232B),
                                  OnboardingTokens.s2,
                                ],
                              ),
                              border: Border.all(color: OnboardingTokens.bevel),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x99000000),
                                  blurRadius: 48,
                                  offset: Offset(0, 24),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    const Icon(
                                      Icons.airplanemode_active,
                                      size: 17,
                                      color: OnboardingTokens.ok,
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: OnboardingTokens.ok
                                            .withValues(alpha: 0.14),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: OnboardingTokens.ok
                                              .withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: Text(
                                        'OFFLINE',
                                        style: GoogleFonts.jetBrainsMono(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 10.5 * 0.04,
                                          color: OnboardingTokens.ok,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    SizedBox(
                                      width: 96,
                                      height: 96,
                                      child: CustomPaint(
                                        painter: _OnDeviceOrbitalPainter(
                                          spinPhase: _spinController.value,
                                          pulsePhase: _pulseController.value,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'On-device AI active',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.jetBrainsMono(
                                        fontSize: 12,
                                        color: OnboardingTokens.ts,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OnboardingTokens.s0
                                        .withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: OnboardingTokens.hairline,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      const Icon(
                                        Icons.lock,
                                        size: 14,
                                        color: OnboardingTokens.ok,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          'Stays on phone',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.dmSans(
                                            fontSize: 11.5,
                                            color: OnboardingTokens.ts,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Docked boundary tags
                  Positioned(
                    left: 0,
                    top: 72,
                    child: _DockedTag(
                      icon: Icons.videocam,
                      label: 'Recordings',
                      progress: tag1Anim.value,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 160,
                    child: _DockedTag(
                      icon: Icons.person,
                      label: 'Test accounts',
                      progress: tag2Anim.value,
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 48,
                    child: _DockedTag(
                      icon: Icons.terminal,
                      label: 'Logs',
                      progress: tag3Anim.value,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DockedTag extends StatelessWidget {
  const _DockedTag({
    required this.icon,
    required this.label,
    required this.progress,
  });

  final IconData icon;
  final String label;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    return Opacity(
      opacity: p,
      child: Transform.translate(
        offset: Offset(0, 10 * (1 - p)),
        child: Transform.scale(
          scale: 0.92 + 0.08 * p,
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: OnboardingTokens.s2.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: OnboardingTokens.bevel),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x80000000),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 14, color: OnboardingTokens.ok),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: OnboardingTokens.tp,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MarchingBoundaryPainter extends CustomPainter {
  const _MarchingBoundaryPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 2, size.width - 4, size.height - 4),
      const Radius.circular(44),
    );
    final path = Path()..addRRect(rrect);

    final paint = Paint()
      ..color = OnboardingTokens.ok.withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    const dash = 6.0;
    const gap = 6.0;
    const step = dash + gap;
    final shift = phase * 144.0;

    for (final PathMetric metric in path.computeMetrics()) {
      final total = metric.length;
      double dist = -(shift % step);
      while (dist < total) {
        final start = dist.clamp(0.0, total);
        final end = (dist + dash).clamp(0.0, total);
        if (end > start) {
          canvas.drawPath(metric.extractPath(start, end), paint);
        }
        dist += step;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MarchingBoundaryPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class _OnDeviceOrbitalPainter extends CustomPainter {
  const _OnDeviceOrbitalPainter({
    required this.spinPhase,
    required this.pulsePhase,
  });

  final double spinPhase;
  final double pulsePhase;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 80.0;
    canvas.save();
    canvas.scale(scale, scale);
    const center = Offset(40, 40);

    // Expanding yellow pulse ring
    if (pulsePhase > 0 && pulsePhase < 0.7) {
      final k = OnboardingTokens.std.transform(pulsePhase / 0.7);
      final pulseOpacity = 0.85 * (1 - k);
      final pulseRadius = 28.0 * (1.0 + 0.42 * k);
      final pulsePaint = Paint()
        ..color = OnboardingTokens.y500.withValues(alpha: pulseOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(center, pulseRadius, pulsePaint);
    }

    // Spinning dashed orbital ring + cardinal green ticks
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(spinPhase * 2 * math.pi);
    canvas.translate(-center.dx, -center.dy);

    final orbitCircle = Path()
      ..addOval(Rect.fromCircle(center: center, radius: 36));
    final orbitPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;

    for (final PathMetric metric in orbitCircle.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final end = math.min(dist + 2.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), orbitPaint);
        dist += 8.0; // dash 2 + gap 6
      }
    }

    final tickPaint = Paint()
      ..color = OnboardingTokens.ok
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(40, 2), const Offset(40, 7), tickPaint);
    canvas.drawLine(const Offset(40, 73), const Offset(40, 78), tickPaint);
    canvas.drawLine(const Offset(2, 40), const Offset(7, 40), tickPaint);
    canvas.drawLine(const Offset(73, 40), const Offset(78, 40), tickPaint);
    canvas.restore();

    // Inner target circle + yellow diagonal quarters + center dot
    final ringPaint = Paint()
      ..color = OnboardingTokens.tp
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(center, 24, ringPaint);

    final quarterPaint = Paint()
      ..color = OnboardingTokens.y500
      ..style = PaintingStyle.fill;
    final quarterRect = Rect.fromCircle(center: center, radius: 24);
    canvas.drawArc(quarterRect, -math.pi / 2, math.pi / 2, true, quarterPaint);
    canvas.drawArc(quarterRect, math.pi / 2, math.pi / 2, true, quarterPaint);

    canvas.drawCircle(
      center,
      4.5,
      Paint()
        ..color = OnboardingTokens.s2
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      4.5,
      Paint()
        ..color = OnboardingTokens.tp
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OnDeviceOrbitalPainter oldDelegate) =>
      oldDelegate.spinPhase != spinPhase ||
      oldDelegate.pulsePhase != pulsePhase;
}
