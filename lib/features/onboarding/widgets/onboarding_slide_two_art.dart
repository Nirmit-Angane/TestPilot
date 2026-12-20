import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import 'onboarding_theme.dart';

/// 03._onboarding_slide_2 — Forensic crash dossier card with hazard stripe,
/// looping 13s crash-flash video scrubber, recessed stack trace, and
/// staggered evidence checklist.
class OnboardingSlideTwoArt extends StatefulWidget {
  const OnboardingSlideTwoArt({super.key});

  @override
  State<OnboardingSlideTwoArt> createState() => _OnboardingSlideTwoArtState();
}

class _OnboardingSlideTwoArtState extends State<OnboardingSlideTwoArt>
    with TickerProviderStateMixin {
  static const int _entranceTotalMs = 1250;

  late final AnimationController _entranceController;
  late final AnimationController _scrubController;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _entranceTotalMs),
    );
    // 13s timeline played at 2x speed = 6.5s loop, matching `((now-t0)/1000 * 2) % 13`
    _scrubController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6500),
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
      // Reduced-motion snapshot: 0:09 / 0:13 (69%) with CRASH overlay active
      _scrubController.value = 9.0 / 13.0;
    } else {
      _entranceController.forward();
      _scrubController.repeat();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _scrubController.dispose();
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

    return OnboardingArtStage(
      spotlightColor: OnboardingTokens.crit.withValues(alpha: 0.07),
      spotlightAlignment: const Alignment(0, -0.4),
      gridAlpha: 0.03,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final cardWidth = constraints.maxWidth > 0 ? constraints.maxWidth : 336.0;
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: cardWidth,
              child: AnimatedBuilder(
                animation: _entranceController,
                builder: (BuildContext context, Widget? child) {
                  final cardVal = cardAnim.value;
                  return Opacity(
                    opacity: cardVal,
                    child: Transform.translate(
                      offset: Offset(0, 20 * (1 - cardVal)),
                      child: Transform.scale(
                        scale: 0.97 + 0.03 * cardVal,
                        child: Container(
                          decoration: BoxDecoration(
                            color: OnboardingTokens.s2,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: OnboardingTokens.crit.withValues(
                                alpha: 0.38,
                              ),
                            ),
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x8C000000),
                                blurRadius: 44,
                                offset: Offset(0, 22),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(17),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                const SizedBox(
                                  height: 3,
                                  child: CustomPaint(
                                    painter: _CrashHazardStripePainter(),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: <Widget>[
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: OnboardingTokens.crit
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(7),
                                              border: Border.all(
                                                color: OnboardingTokens.crit
                                                    .withValues(alpha: 0.4),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                const Icon(
                                                  Icons.error,
                                                  size: 13,
                                                  color: OnboardingTokens.crit,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'CRITICAL',
                                                  style: GoogleFonts.jetBrainsMono(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 11 * 0.04,
                                                    color: OnboardingTokens
                                                        .critText,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            'STEP 023',
                                            style: GoogleFonts.jetBrainsMono(
                                              fontSize: 11,
                                              color: OnboardingTokens.tt,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        'Crash on a 70-letter name in Create account',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w700,
                                          height: 22 / 16.5,
                                          letterSpacing: -0.2,
                                          color: OnboardingTokens.tp,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      AnimatedBuilder(
                                        animation: _scrubController,
                                        builder: (
                                          BuildContext context,
                                          Widget? child,
                                        ) {
                                          final seconds =
                                              _scrubController.value * 13.0;
                                          return _VideoClipRow(
                                            seconds: seconds,
                                            progress: _scrubController.value,
                                          );
                                        },
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: OnboardingTokens.s0,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: OnboardingTokens.hairline,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              'IllegalArgumentException: length 70 > max 64',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.jetBrainsMono(
                                                fontSize: 10,
                                                height: 15 / 10,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    OnboardingTokens.critText,
                                              ),
                                            ),
                                            Text(
                                              'at com.buggyshop.auth.ProfileForm.submit(ProfileForm.kt:142)',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.jetBrainsMono(
                                                fontSize: 10,
                                                height: 15 / 10,
                                                color: OnboardingTokens.tt,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      _EvidenceRow(
                                        label: 'Video clip',
                                        meta: '13 s',
                                        showTopDivider: false,
                                        rowProgress: _interval(350, 730).value,
                                        iconScale: _interval(520, 800).value,
                                      ),
                                      _EvidenceRow(
                                        label: 'Steps to reproduce',
                                        meta: '7 steps',
                                        showTopDivider: true,
                                        rowProgress: _interval(500, 880).value,
                                        iconScale: _interval(670, 950).value,
                                      ),
                                      _EvidenceRow(
                                        label: 'Crash log',
                                        meta: 'stack trace',
                                        showTopDivider: true,
                                        rowProgress: _interval(650, 1030).value,
                                        iconScale: _interval(820, 1100).value,
                                      ),
                                      _EvidenceRow(
                                        label: 'Device details',
                                        meta: 'Pixel 8 · Android 15',
                                        showTopDivider: true,
                                        rowProgress: _interval(800, 1180).value,
                                        iconScale: _interval(970, 1250).value,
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
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _VideoClipRow extends StatelessWidget {
  const _VideoClipRow({
    required this.seconds,
    required this.progress,
  });

  final double seconds;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final isCrash = seconds >= 8.8 && seconds <= 11.2;
    final secInt = seconds.floor().clamp(0, 13);
    final timeStr = '0:${secInt < 10 ? '0$secInt' : '$secInt'} / 0:13';

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: OnboardingTokens.s0,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: OnboardingTokens.hairline),
      ),
      child: Row(
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 62,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFF6F5FB),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: isCrash
                    ? OnboardingTokens.crit
                    : Colors.white.withValues(alpha: 0.1),
              ),
              boxShadow: isCrash
                  ? <BoxShadow>[
                      BoxShadow(
                        color: OnboardingTokens.crit.withValues(alpha: 0.55),
                        blurRadius: 12,
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                children: <Widget>[
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 10,
                    child: Container(color: const Color(0xFF6C4CF1)),
                  ),
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Icon(
                        Icons.play_circle,
                        size: 20,
                        color: Color(0xFF1A1A2E),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 120),
                      opacity: isCrash ? 1.0 : 0.0,
                      child: Container(
                        color: const Color(0xE0FF3A30),
                        alignment: Alignment.center,
                        child: Text(
                          'CRASH',
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 9 * 0.08,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'bug_23_crash.mp4',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: OnboardingTokens.tp,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      timeStr,
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 11,
                        color: OnboardingTokens.ts,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints box) {
                    final barW = box.maxWidth;
                    return Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: OnboardingTokens.s3,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: Stack(
                          children: <Widget>[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: barW * progress.clamp(0.0, 1.0),
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: <Color>[
                                      OnboardingTokens.critText,
                                      OnboardingTokens.crit,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: barW * 0.69,
                              top: 0,
                              bottom: 0,
                              width: 2,
                              child: Container(
                                color: Colors.white.withValues(alpha: 0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EvidenceRow extends StatelessWidget {
  const _EvidenceRow({
    required this.label,
    required this.meta,
    required this.showTopDivider,
    required this.rowProgress,
    required this.iconScale,
  });

  final String label;
  final String meta;
  final bool showTopDivider;
  final double rowProgress;
  final double iconScale;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: rowProgress.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(-8 * (1 - rowProgress.clamp(0.0, 1.0)), 0),
        child: Container(
          height: 31,
          decoration: BoxDecoration(
            border: showTopDivider
                ? const Border(
                    top: BorderSide(color: OnboardingTokens.hairline),
                  )
                : null,
          ),
          child: Row(
            children: <Widget>[
              Transform.scale(
                scale: iconScale.clamp(0.0, 1.0),
                child: const Icon(
                  Icons.check_circle,
                  size: 16,
                  color: OnboardingTokens.ok,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    color: OnboardingTokens.tp,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 11,
                    color: OnboardingTokens.tt,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CrashHazardStripePainter extends CustomPainter {
  const _CrashHazardStripePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = OnboardingTokens.s1;
    final stripe = Paint()..color = OnboardingTokens.crit;
    canvas.drawRect(Offset.zero & size, bg);

    const stripeWidth = 8.0;
    final total = size.width + size.height * 2;
    for (double x = -size.height; x < total; x += stripeWidth * 2) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + stripeWidth, size.height)
        ..lineTo(x + stripeWidth + size.height, 0)
        ..lineTo(x + size.height, 0)
        ..close();
      canvas.drawPath(path, stripe);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
