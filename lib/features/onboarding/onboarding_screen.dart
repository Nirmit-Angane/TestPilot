import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/routes/app_routes.dart';
import '../../core/theme/app_theme.dart';
import 'widgets/onboarding_slide_one_art.dart';
import 'widgets/onboarding_slide_three_art.dart';
import 'widgets/onboarding_slide_two_art.dart';
import 'widgets/onboarding_theme.dart';

/// 02._onboarding_slide_1, 03._onboarding_slide_2, 04._onboarding_slide_3.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.initialPage = 0});

  final int initialPage;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<_OnboardingSlideMeta> _slides = <_OnboardingSlideMeta>[
    _OnboardingSlideMeta(
      stepLabel: '01 / 03',
      accentColor: OnboardingTokens.y500,
      glowColor: Color(0x26F5C400), // rgba(245,196,0,.15)
      title: 'Your phone tests your app',
      body:
          'Pick an app and press start. TestPilot taps, types and explores every screen like a real user.',
      ctaLabel: 'Next',
      showSkip: true,
    ),
    _OnboardingSlideMeta(
      stepLabel: '02 / 03',
      accentColor: OnboardingTokens.crit,
      glowColor: Color(0x29FF5A4E), // rgba(255,90,78,.16)
      title: 'Bugs come with proof',
      body:
          'Every bug includes a video clip, exact steps to reproduce, the crash log, and device details.',
      ctaLabel: 'Next',
      showSkip: true,
    ),
    _OnboardingSlideMeta(
      stepLabel: '03 / 03',
      accentColor: OnboardingTokens.ok,
      glowColor: Color(0x293DBE7A), // rgba(61,190,122,.16)
      title: 'Private and offline',
      body:
          'All AI runs right on your phone. Your app, test accounts, recordings, and logs never leave your device.',
      ctaLabel: 'Get started',
      showSkip: false,
    ),
  ];

  late final PageController _pageController;
  late int _currentPage;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(0, _slides.length - 1);
    _pageController = PageController(initialPage: _currentPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: OnboardingTokens.ease,
      );
    } else {
      Get.offAllNamed<void>(AppRoutes.welcome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentPage];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: OnboardingTokens.s1,
        body: Stack(
          children: <Widget>[
            // Ambient top elliptical glow matching active slide accent
            Positioned(
              left: -40,
              right: -40,
              top: -40,
              height: 360,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 320),
                  curve: OnboardingTokens.std,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.8),
                      radius: 0.9,
                      colors: <Color>[
                        slide.glowColor,
                        slide.glowColor.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _OnboardingTopBar(
                    stepLabel: slide.stepLabel,
                    accentColor: slide.accentColor,
                    showSkip: slide.showSkip,
                    onSkip: () => Get.offAllNamed<void>(AppRoutes.welcome),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: (int index) =>
                          setState(() => _currentPage = index),
                      children: const <Widget>[
                        _OnboardingSlidePage(
                          art: OnboardingSlideOneArt(),
                          title: 'Your phone tests your app',
                          body:
                              'Pick an app and press start. TestPilot taps, types and explores every screen like a real user.',
                        ),
                        _OnboardingSlidePage(
                          art: OnboardingSlideTwoArt(),
                          title: 'Bugs come with proof',
                          body:
                              'Every bug includes a video clip, exact steps to reproduce, the crash log, and device details.',
                        ),
                        _OnboardingSlidePage(
                          art: OnboardingSlideThreeArt(),
                          title: 'Private and offline',
                          body:
                              'All AI runs right on your phone. Your app, test accounts, recordings, and logs never leave your device.',
                        ),
                      ],
                    ),
                  ),
                  _OnboardingControls(
                    currentPage: _currentPage,
                    pageCount: _slides.length,
                    ctaLabel: slide.ctaLabel,
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingSlideMeta {
  const _OnboardingSlideMeta({
    required this.stepLabel,
    required this.accentColor,
    required this.glowColor,
    required this.title,
    required this.body,
    required this.ctaLabel,
    required this.showSkip,
  });

  final String stepLabel;
  final Color accentColor;
  final Color glowColor;
  final String title;
  final String body;
  final String ctaLabel;
  final bool showSkip;
}

class _OnboardingTopBar extends StatelessWidget {
  const _OnboardingTopBar({
    required this.stepLabel,
    required this.accentColor,
    required this.showSkip,
    required this.onSkip,
  });

  final String stepLabel;
  final Color accentColor;
  final bool showSkip;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 16, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: OnboardingTokens.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                      boxShadow: <BoxShadow>[
                        BoxShadow(color: accentColor, blurRadius: 8),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    stepLabel,
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 11,
                      letterSpacing: 11 * 0.06,
                      color: OnboardingTokens.ts,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (showSkip)
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  foregroundColor: OnboardingTokens.ts,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Skip',
                  style: GoogleFonts.dmSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: OnboardingTokens.ts,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingSlidePage extends StatelessWidget {
  const _OnboardingSlidePage({
    required this.art,
    required this.title,
    required this.body,
  });

  final Widget art;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: art),
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: GoogleFonts.archivoBlack(
                    fontSize: 29,
                    fontWeight: FontWeight.w400,
                    height: 34 / 29,
                    letterSpacing: -0.4,
                    color: OnboardingTokens.tp,
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Text(
                    body,
                    style: GoogleFonts.dmSans(
                      fontSize: 15.5,
                      height: 23 / 15.5,
                      color: OnboardingTokens.ts,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingControls extends StatelessWidget {
  const _OnboardingControls({
    required this.currentPage,
    required this.pageCount,
    required this.ctaLabel,
    required this.onPressed,
  });

  final int currentPage;
  final int pageCount;
  final String ctaLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: List<Widget>.generate(pageCount, (int i) {
              final active = i == currentPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: OnboardingTokens.ease,
                margin: EdgeInsets.only(right: i == pageCount - 1 ? 0 : 8),
                width: active ? 28 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active ? OnboardingTokens.y500 : OnboardingTokens.s4,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: active
                      ? <BoxShadow>[
                          BoxShadow(
                            color: OnboardingTokens.y500.withValues(alpha: 0.4),
                            blurRadius: 12,
                          ),
                        ]
                      : null,
                ),
              );
            }),
          ),
          const SizedBox(height: 20),
          _OnboardingCtaButton(
            label: ctaLabel,
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}

class _OnboardingCtaButton extends StatefulWidget {
  const _OnboardingCtaButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  State<_OnboardingCtaButton> createState() => _OnboardingCtaButtonState();
}

class _OnboardingCtaButtonState extends State<_OnboardingCtaButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x38F5C400),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: _pressed
                          ? const LinearGradient(
                              colors: <Color>[
                                OnboardingTokens.y600,
                                OnboardingTokens.y600,
                              ],
                            )
                          : const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                OnboardingTokens.y400,
                                OnboardingTokens.y500,
                              ],
                            ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 1,
                    child: ColoredBox(
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        widget.label,
                        style: GoogleFonts.dmSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F1115),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward,
                        size: 20,
                        color: Color(0xFF0F1115),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
