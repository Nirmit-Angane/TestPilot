import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'onboarding_theme.dart';

/// 02._onboarding_slide_1 — Dual mini-phone flow with animated yellow tap
/// reticles, dashed connector bus, traveling pilot dot, and telemetry console pill.
class OnboardingSlideOneArt extends StatefulWidget {
  const OnboardingSlideOneArt({super.key});

  @override
  State<OnboardingSlideOneArt> createState() => _OnboardingSlideOneArtState();
}

class _OnboardingSlideOneArtState extends State<OnboardingSlideOneArt>
    with TickerProviderStateMixin {
  late final AnimationController _cycleController;
  late final AnimationController _flowController;
  late final AnimationController _blinkController;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _cycleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5400),
    );
    _flowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion || Get.testMode) {
      // Reduced-motion snapshot: reticle A visible, caption at TAP · Continue.
      _cycleController.value = 0.16;
      _flowController.value = 0.0;
      _blinkController.value = 0.0;
    } else {
      _cycleController.repeat();
      _flowController.repeat();
      _blinkController.repeat();
    }
  }

  @override
  void dispose() {
    _cycleController.dispose();
    _flowController.dispose();
    _blinkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingArtStage(
      spotlightColor: OnboardingTokens.y500.withValues(alpha: 0.06),
      spotlightAlignment: const Alignment(0, -0.04),
      gridAlpha: 0.035,
      showCrosshairs: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[
            _cycleController,
            _flowController,
            _blinkController,
          ]),
          builder: (BuildContext context, Widget? child) {
            final t = _cycleController.value;
            final reticleA = _reticleState(t, start: 0.04, peak: 0.10, holdEnd: 0.24, end: 0.30);
            final reticleB = _reticleState(t, start: 0.54, peak: 0.60, holdEnd: 0.84, end: 0.92);
            final travel = _travelState(t);

            final ledOpacity = _blinkController.value < 0.5
                ? 1.0 - 0.65 * (_blinkController.value * 2)
                : 0.35 + 0.65 * ((_blinkController.value - 0.5) * 2);

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    _MiniAppPhone(
                      headerTitle: 'BuggyShop',
                      headerIcon: Icons.person_add,
                      body: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Create account',
                            style: GoogleFonts.dmSans(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.1,
                              color: const Color(0xFF17181B),
                            ),
                          ),
                          const SizedBox(height: 5),
                          const _MiniField('Riya Sharma'),
                          const SizedBox(height: 5),
                          const _MiniField('riya@mail.com'),
                          const SizedBox(height: 5),
                          const _MiniField('••••••••'),
                          const Spacer(),
                          Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: <Widget>[
                              Container(
                                height: 24,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF6C4CF1),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Continue',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              _TapReticle(
                                opacity: reticleA.opacity,
                                scale: reticleA.scale,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: SizedBox(
                        width: 54,
                        height: 24,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            CustomPaint(
                              size: const Size(54, 24),
                              painter: _ConnectorBusPainter(
                                phase: _flowController.value,
                              ),
                            ),
                            if (travel.opacity > 0)
                              Positioned(
                                left: travel.left,
                                top: 8,
                                child: Opacity(
                                  opacity: travel.opacity,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: OnboardingTokens.y500,
                                      shape: BoxShape.circle,
                                      boxShadow: <BoxShadow>[
                                        BoxShadow(
                                          color: OnboardingTokens.y500,
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    _MiniAppPhone(
                      headerTitle: 'Shop',
                      headerIcon: Icons.shopping_cart,
                      body: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: <Widget>[
                              const _MiniCatalogCard(
                                icon: Icons.shopping_bag,
                                thumbHeight: 34,
                                name: 'Canvas bag',
                                price: '₹1,299.00',
                              ),
                              _TapReticle(
                                opacity: reticleB.opacity,
                                scale: reticleB.scale,
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          const _MiniCatalogCard(
                            icon: Icons.water_drop,
                            thumbHeight: 26,
                            name: 'Water bottle',
                            price: '₹349',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _TelemetryConsolePill(
                  cycle: t,
                  ledOpacity: ledOpacity,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

({double opacity, double scale}) _reticleState(
  double t, {
  required double start,
  required double peak,
  required double holdEnd,
  required double end,
}) {
  if (t < start || t > end) return (opacity: 0.0, scale: 1.4);
  if (t < peak) {
    final k = OnboardingTokens.std.transform((t - start) / (peak - start));
    return (opacity: k, scale: 1.4 - 0.4 * k);
  }
  if (t <= holdEnd) return (opacity: 1.0, scale: 1.0);
  final k = OnboardingTokens.std.transform((t - holdEnd) / (end - holdEnd));
  return (opacity: 1.0 - k, scale: 1.0 - 0.25 * k);
}

({double opacity, double left}) _travelState(double t) {
  if (t < 0.26 || t > 0.56) return (opacity: 0.0, left: 2.0);
  if (t < 0.30) {
    final k = OnboardingTokens.std.transform((t - 0.26) / 0.04);
    final pos = OnboardingTokens.std.transform((t - 0.26) / 0.26);
    return (opacity: k, left: 2.0 + 42.0 * pos);
  }
  if (t <= 0.52) {
    final pos = OnboardingTokens.std.transform((t - 0.26) / 0.26);
    return (opacity: 1.0, left: 2.0 + 42.0 * pos);
  }
  final k = OnboardingTokens.std.transform((t - 0.52) / 0.04);
  return (opacity: 1.0 - k, left: 44.0);
}

class _MiniAppPhone extends StatelessWidget {
  const _MiniAppPhone({
    required this.headerTitle,
    required this.headerIcon,
    required this.body,
  });

  final String headerTitle;
  final IconData headerIcon;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 118,
      height: 212,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF2A2E38), Color(0xFF16191F)],
        ),
        border: Border.all(color: OnboardingTokens.bevel),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x8C000000),
            blurRadius: 36,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          color: const Color(0xFFF7F6FC),
          child: Column(
            children: <Widget>[
              Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0xFF6C4CF1), Color(0xFF5736E6)],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        headerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.dmSans(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(headerIcon, size: 12, color: Colors.white),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniField extends StatelessWidget {
  const _MiniField(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 19,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xFFDDDCEB)),
      ),
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.dmSans(
          fontSize: 7,
          color: const Color(0xFF5B5E66),
        ),
      ),
    );
  }
}

class _MiniCatalogCard extends StatelessWidget {
  const _MiniCatalogCard({
    required this.icon,
    required this.thumbHeight,
    required this.name,
    required this.price,
  });

  final IconData icon;
  final double thumbHeight;
  final String name;
  final String price;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E3F1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            height: thumbHeight,
            decoration: BoxDecoration(
              color: const Color(0xFFEDEAF9),
              borderRadius: BorderRadius.circular(5),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 15, color: const Color(0xFF6C4CF1)),
          ),
          const SizedBox(height: 2),
          Text(
            name,
            style: GoogleFonts.dmSans(
              fontSize: 7.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF17181B),
            ),
          ),
          Text(
            price,
            style: GoogleFonts.dmSans(
              fontSize: 7.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF6C4CF1),
            ),
          ),
        ],
      ),
    );
  }
}

class _TapReticle extends StatelessWidget {
  const _TapReticle({
    required this.opacity,
    required this.scale,
  });

  final double opacity;
  final double scale;

  @override
  Widget build(BuildContext context) {
    if (opacity <= 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: scale,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: OnboardingTokens.y500,
                      width: 1.5,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: OnboardingTokens.y500.withValues(alpha: 0.18),
                        spreadRadius: 3,
                      ),
                      BoxShadow(
                        color: OnboardingTokens.y500.withValues(alpha: 0.5),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1.5,
                  height: 32,
                  color: OnboardingTokens.y500,
                ),
                Container(
                  width: 32,
                  height: 1.5,
                  color: OnboardingTokens.y500,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectorBusPainter extends CustomPainter {
  const _ConnectorBusPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final dashPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round;

    const dashWidth = 4.0;
    const gapWidth = 5.0;
    const step = dashWidth + gapWidth;
    final offset = (phase * 18.0) % step;

    for (double x = 2 + offset; x < 44; x += step) {
      final startX = x.clamp(2.0, 44.0);
      final endX = (x + dashWidth).clamp(2.0, 44.0);
      if (endX > startX) {
        canvas.drawLine(Offset(startX, 12), Offset(endX, 12), dashPaint);
      }
    }

    final arrowPaint = Paint()
      ..color = OnboardingTokens.ts
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final arrow = Path()
      ..moveTo(41, 7.5)
      ..lineTo(47, 12)
      ..lineTo(41, 16.5);
    canvas.drawPath(arrow, arrowPaint);
  }

  @override
  bool shouldRepaint(covariant _ConnectorBusPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class _TelemetryConsolePill extends StatelessWidget {
  const _TelemetryConsolePill({
    required this.cycle,
    required this.ledOpacity,
  });

  final double cycle;
  final double ledOpacity;

  @override
  Widget build(BuildContext context) {
    final caption = _captionFor(cycle);
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: OnboardingTokens.s0,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: OnboardingTokens.bevel),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Opacity(
            opacity: ledOpacity.clamp(0.0, 1.0),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: OnboardingTokens.y500,
                shape: BoxShape.circle,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: OnboardingTokens.y500,
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 146,
            height: 16,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Opacity(
                opacity: caption.opacity.clamp(0.0, 1.0),
                child: RichText(
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  text: TextSpan(
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 11,
                      height: 16 / 11,
                      color: OnboardingTokens.ts,
                    ),
                    children: <InlineSpan>[
                      TextSpan(
                        text: caption.tag,
                        style: const TextStyle(
                          color: OnboardingTokens.y500,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const TextSpan(text: ' · '),
                      TextSpan(
                        text: caption.label,
                        style: const TextStyle(
                          color: OnboardingTokens.tp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ({String tag, String label, double opacity}) _captionFor(double t) {
    if (t <= 0.32) {
      return (
        tag: 'TAP',
        label: 'Continue',
        opacity: _fadeWindow(t, 0.03, 0.07, 0.29, 0.32),
      );
    }
    if (t <= 0.56) {
      return (
        tag: 'NAV',
        label: '/catalog',
        opacity: _fadeWindow(t, 0.31, 0.35, 0.53, 0.56),
      );
    }
    return (
      tag: 'TAP',
      label: 'Canvas bag',
      opacity: _fadeWindow(t, 0.55, 0.59, 0.92, 0.96),
    );
  }

  double _fadeWindow(
    double t,
    double inStart,
    double inEnd,
    double outStart,
    double outEnd,
  ) {
    if (t < inStart || t > outEnd) return 0;
    if (t < inEnd) return (t - inStart) / (inEnd - inStart);
    if (t <= outStart) return 1;
    return 1 - (t - outStart) / (outEnd - outStart);
  }
}
