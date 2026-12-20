import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/public_api_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';

/// 01._splash — Crash-test lab splash screen with staged target-mark animation,
/// 20-segment readiness gauge, and session bootstrap routing.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.autoNavigate = true,
    this.settleDuration = const Duration(milliseconds: 200),
  });

  /// Disabled in unit/widget tests that inspect the splash state directly.
  final bool autoNavigate;

  /// Brief hold at 100% ("Ready to test") after the animation completes.
  final Duration settleDuration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const int _totalTimelineMs = 3700;
  static const int _gaugeDelayMs = 1100;
  static const int _segmentCount = 20;

  static const Curve _ease = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve _easeStd = Cubic(0.2, 0.0, 0.0, 1.0);

  late final AnimationController _controller;
  final Completer<void> _animationCompleted = Completer<void>();

  late final Animation<double> _ringAnim;
  late final Animation<double> _q1Anim;
  late final Animation<double> _q2Anim;
  late final Animation<double> _ticksAnim;
  late final Animation<double> _crossAnim;
  late final Animation<double> _wordAnim;
  late final Animation<double> _topAnim;
  late final Animation<double> _tagAnim;
  late final Animation<double> _footerAnim;
  late final Animation<double> _gaugeAnim;

  String _versionLabel = 'v1.0.0';
  bool _animationStarted = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _totalTimelineMs),
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed &&
            !_animationCompleted.isCompleted) {
          _animationCompleted.complete();
        }
      });

    _ringAnim = _interval(100, 800, _ease);
    _q1Anim = _interval(650, 1070, _ease);
    _q2Anim = _interval(750, 1170, _ease);
    _ticksAnim = _interval(700, 1200, _easeStd);
    _wordAnim = _interval(850, 1350, _ease);
    _topAnim = _interval(900, 1300, _easeStd);
    _tagAnim = _interval(1050, 1550, _easeStd);
    _crossAnim = _interval(1100, 1400, _easeStd);
    _footerAnim = _interval(1100, 1600, _easeStd);
    _gaugeAnim = _interval(_gaugeDelayMs, _totalTimelineMs, Curves.easeInOutQuad);

    unawaited(_loadVersion());

    if (widget.autoNavigate) {
      unawaited(_bootstrapAndRoute());
    }
  }

  Animation<double> _interval(int startMs, int endMs, Curve curve) {
    return CurvedAnimation(
      parent: _controller,
      curve: Interval(
        startMs / _totalTimelineMs,
        endMs / _totalTimelineMs,
        curve: curve,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animationStarted) return;
    _animationStarted = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      if (!_animationCompleted.isCompleted) {
        _animationCompleted.complete();
      }
    } else {
      // Start the animation after the first frame actually paints so cold-start
      // shader compilation / engine boot never consumes the animation timeline.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _controller.forward();
      });
    }
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted || info.version.isEmpty) return;
      setState(() {
        _versionLabel = 'v${info.version}';
      });
    } catch (_) {
      // Keep default v1.0.0 when package_info_plus is unavailable (e.g. tests).
    }
  }

  Future<void> _bootstrapAndRoute() async {
    BootstrapOutcome outcome = BootstrapOutcome.signedOut;
    if (Get.isRegistered<AuthService>()) {
      try {
        outcome = await Get.find<AuthService>().bootstrap();
      } catch (_) {
        outcome = BootstrapOutcome.signedOut;
      }
    }
    if (Get.isRegistered<PublicApiService>()) {
      unawaited(Get.find<PublicApiService>().checkForAppUpdate());
    }

    await _animationCompleted.future;
    if (!mounted) return;

    await Future<void>.delayed(widget.settleDuration);
    if (!mounted) return;

    switch (outcome) {
      case BootstrapOutcome.authenticated:
      case BootstrapOutcome.offlineAuthenticated:
      case BootstrapOutcome.guest:
        Get.offAllNamed<void>(AppRoutes.home);
        break;
      case BootstrapOutcome.sessionRevoked:
        Get.offAllNamed<void>(AppRoutes.login);
        break;
      case BootstrapOutcome.signedOut:
        Get.offAllNamed<void>(AppRoutes.onboarding);
        break;
    }
  }

  @override
  void dispose() {
    if (!_animationCompleted.isCompleted) {
      _animationCompleted.complete();
    }
    _controller.dispose();
    super.dispose();
  }

  String _statusMessageFor(int percent) {
    if (percent >= 100) return 'Ready to test';
    if (percent >= 75) return 'Checking permissions';
    if (percent >= 35) return 'Loading on-device model';
    return 'Starting test engine';
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.surface1,
        body: Stack(
          children: <Widget>[
            const Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _SplashGridPainter()),
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.margin,
                          AppSpacing.xl,
                          AppSpacing.margin,
                          AppSpacing.xl,
                        ),
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (BuildContext context, Widget? child) {
                            final percent = (_gaugeAnim.value * 100)
                                .round()
                                .clamp(0, 100);
                            final activeCells = (_gaugeAnim.value * _segmentCount)
                                .round()
                                .clamp(0, _segmentCount);
                            final pctLabel = percent < 10
                                ? '0$percent%'
                                : '$percent%';

                            return Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                _SplashTopBar(
                                  opacity: _topAnim.value,
                                  versionLabel: _versionLabel,
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.xl,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Semantics(
                                        label:
                                            'TestPilot crash-test target logo',
                                        image: true,
                                        child: SizedBox(
                                          width: 176,
                                          height: 176,
                                          child: CustomPaint(
                                            painter: _SplashTargetMarkPainter(
                                              ringProgress: _ringAnim.value,
                                              q1Progress: _q1Anim.value,
                                              q2Progress: _q2Anim.value,
                                              ticksOpacity: _ticksAnim.value,
                                              crossOpacity: _crossAnim.value,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.xxl),
                                      Opacity(
                                        opacity: _wordAnim.value,
                                        child: Transform.translate(
                                          offset: Offset(
                                            0,
                                            6 * (1 - _wordAnim.value),
                                          ),
                                          child: Text(
                                            'TestPilot',
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.archivoBlack(
                                              fontSize: 40,
                                              fontWeight: FontWeight.w400,
                                              height: 44 / 40,
                                              letterSpacing: -0.4,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.sm),
                                      Opacity(
                                        opacity: _tagAnim.value,
                                        child: Text(
                                          'AI tester on your phone',
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.dmSans(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w400,
                                            height: 22 / 15,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Opacity(
                                  opacity: _footerAnim.value,
                                  child: _SplashFooter(
                                    statusMessage: _statusMessageFor(percent),
                                    percentLabel: pctLabel,
                                    activeSegments: activeCells,
                                    totalSegments: _segmentCount,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashTopBar extends StatelessWidget {
  const _SplashTopBar({
    required this.opacity,
    required this.versionLabel,
  });

  final double opacity;
  final String versionLabel;

  @override
  Widget build(BuildContext context) {
    final textStyle = AppTypography.monoSm.copyWith(
      color: AppColors.textTertiary,
    );

    return Opacity(
      opacity: opacity,
      child: SizedBox(
        height: 32,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text('Offline', style: textStyle),
              ],
            ),
            Text(versionLabel, style: textStyle),
          ],
        ),
      ),
    );
  }
}

class _SplashFooter extends StatelessWidget {
  const _SplashFooter({
    required this.statusMessage,
    required this.percentLabel,
    required this.activeSegments,
    required this.totalSegments,
  });

  final String statusMessage;
  final String percentLabel;
  final int activeSegments;
  final int totalSegments;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text(
              statusMessage,
              style: AppTypography.monoSm.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              percentLabel,
              style: AppTypography.monoSm.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SizedBox(
          height: 8,
          child: Row(
            children: List<Widget>.generate(totalSegments, (int index) {
              final isOn = index < activeSegments;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: index == totalSegments - 1 ? 0 : 3,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: const Cubic(0.2, 0.0, 0.0, 1.0),
                    decoration: BoxDecoration(
                      color: isOn ? AppColors.yellow500 : AppColors.surface3,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.surface3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(
                Icons.lock_outline,
                size: 14,
                color: AppColors.textTertiary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  'Runs on-device. Your app data stays on this phone.',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Renders the subtle 32px crash-test-lab grid fading out elliptically from
/// `(50%, 44%)` matching `.grid` in `01._splash/code.html` in a single GPU pass.
class _SplashGridPainter extends CustomPainter {
  const _SplashGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    const step = 32.0;
    final bounds = Offset.zero & size;
    final lineColor = AppColors.surface2.withValues(alpha: 0.9);

    final gridPaint = Paint()
      ..strokeWidth = 1.0
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.5,
        colors: <Color>[lineColor, lineColor.withValues(alpha: 0)],
        transform: _EllipticalGradientTransform(
          center: Offset(size.width * 0.5, size.height * 0.44),
          rx: size.width * 0.62,
          ry: size.height * 0.40,
        ),
      ).createShader(bounds);

    final centerX = size.width / 2;
    final centerY = size.height / 2;

    for (double x = centerX % step; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = centerY % step; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _EllipticalGradientTransform extends GradientTransform {
  const _EllipticalGradientTransform({
    required this.center,
    required this.rx,
    required this.ry,
  });

  final Offset center;
  final double rx;
  final double ry;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final baseRadius = bounds.shortestSide * 0.5;
    if (baseRadius <= 0) return Matrix4.identity();
    final sx = rx / baseRadius;
    final sy = ry / baseRadius;
    final cx = bounds.center.dx;
    final cy = bounds.center.dy;
    return Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0.0, 1.0)
      ..scaleByDouble(sx, sy, 1.0, 1.0)
      ..translateByDouble(-cx, -cy, 0.0, 1.0);
  }
}

/// Renders the 176x176 crash-test target mark (`viewBox="-40 -40 176 176"`)
/// with staged measurement ticks, ring draw, diagonal quarter lock-in, and
/// center crosshairs.
class _SplashTargetMarkPainter extends CustomPainter {
  const _SplashTargetMarkPainter({
    required this.ringProgress,
    required this.q1Progress,
    required this.q2Progress,
    required this.ticksOpacity,
    required this.crossOpacity,
  });

  final double ringProgress;
  final double q1Progress;
  final double q2Progress;
  final double ticksOpacity;
  final double crossOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 176.0;
    canvas.save();
    canvas.scale(scale, scale);

    // Shift viewBox (-40, -40, 176, 176) to (0, 0, 176, 176)
    canvas.translate(40, 40);
    const center = Offset(48, 48);
    const radius = 40.0;

    // 1. Outer measurement ticks
    if (ticksOpacity > 0) {
      final tickPaint = Paint()
        ..color = AppColors.outline.withValues(alpha: ticksOpacity)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(const Offset(48, -30), const Offset(48, -14), tickPaint);
      canvas.drawLine(const Offset(48, 110), const Offset(48, 126), tickPaint);
      canvas.drawLine(const Offset(-30, 48), const Offset(-14, 48), tickPaint);
      canvas.drawLine(const Offset(110, 48), const Offset(126, 48), tickPaint);
    }

    // 2. Target ring draws clockwise from 12 o'clock (-pi/2)
    if (ringProgress > 0) {
      final ringPaint = Paint()
        ..color = AppColors.yellow500
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * ringProgress.clamp(0.0, 1.0),
        false,
        ringPaint,
      );
    }

    // 3. Quarters lock in from center (top-right first, then bottom-left)
    _drawQuarter(
      canvas: canvas,
      center: center,
      radius: radius,
      startAngle: -math.pi / 2,
      progress: q1Progress,
    );
    _drawQuarter(
      canvas: canvas,
      center: center,
      radius: radius,
      startAngle: math.pi / 2,
      progress: q2Progress,
    );

    // 4. Center hairlines
    if (crossOpacity > 0) {
      final crossPaint = Paint()
        ..color = AppColors.surface1.withValues(alpha: crossOpacity)
        ..strokeWidth = 2;

      canvas.drawLine(const Offset(48, 12), const Offset(48, 84), crossPaint);
      canvas.drawLine(const Offset(12, 48), const Offset(84, 48), crossPaint);
    }

    canvas.restore();
  }

  void _drawQuarter({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double startAngle,
    required double progress,
  }) {
    if (progress <= 0) return;
    final clamped = progress.clamp(0.0, 1.0);
    final quarterScale = 0.6 + 0.4 * clamped;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(quarterScale, quarterScale);
    canvas.translate(-center.dx, -center.dy);

    final fillPaint = Paint()
      ..color = AppColors.yellow500.withValues(alpha: clamped)
      ..style = PaintingStyle.fill;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      math.pi / 2,
      true,
      fillPaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SplashTargetMarkPainter oldDelegate) {
    return oldDelegate.ringProgress != ringProgress ||
        oldDelegate.q1Progress != q1Progress ||
        oldDelegate.q2Progress != q2Progress ||
        oldDelegate.ticksOpacity != ticksOpacity ||
        oldDelegate.crossOpacity != crossOpacity;
  }
}
