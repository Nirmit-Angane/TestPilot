import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 02._onboarding_slide_1, 03._onboarding_slide_2, 04._onboarding_slide_3.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.initialPage = 0});

  final int initialPage;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final PageController _pageController;
  late int _currentPage;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _pageController = PageController(initialPage: widget.initialPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_currentPage < 2) {
      _pageController.nextPage(
        duration: AppDimensions.screenTransition,
        curve: Curves.easeOutCubic,
      );
    } else {
      Get.offAllNamed<void>(AppRoutes.welcome);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.margin,
              AppSpacing.sm,
              AppSpacing.margin,
              0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                TextButton(
                  onPressed: () => Get.offAllNamed<void>(AppRoutes.welcome),
                  child: Text(
                    'Skip',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: (int index) =>
                  setState(() => _currentPage = index),
              children: const <Widget>[
                _OnboardingSlideOne(),
                _OnboardingSlideTwo(),
                _OnboardingSlideThree(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.margin,
              AppSpacing.md,
              AppSpacing.margin,
              AppSpacing.xl,
            ),
            child: Column(
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List<Widget>.generate(3, (int i) {
                    final active = i == _currentPage;
                    return AnimatedContainer(
                      duration: AppDimensions.controlTransition,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.yellow500
                            : AppColors.surface4,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: AppSpacing.lg),
                TpPrimaryButton(
                  label: _currentPage == 2 ? 'Get started' : 'Next',
                  onPressed: _next,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingSlideOne extends StatelessWidget {
  const _OnboardingSlideOne();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: AppSpacing.md),
          TpCard(
            color: AppColors.surface2,
            radius: AppDimensions.radiusCardLg,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'BuggyShop',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const TpStatusBadge(
                      label: 'tap · Continue',
                      color: AppColors.yellow500,
                      icon: Icons.touch_app,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface1,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                    border: Border.all(color: AppColors.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.person_add_outlined,
                            size: 16,
                            color: AppColors.yellow500,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text('Create account', style: AppTypography.titleSm),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text('Riya Sharma', style: AppTypography.monoMd),
                      Text('riya@mail.com', style: AppTypography.monoSm),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.yellow500,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Continue →',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.textOnYellow,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface1,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                    border: Border.all(color: AppColors.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text('Shop', style: AppTypography.titleSm),
                          const Icon(
                            Icons.shopping_cart_outlined,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.shopping_bag_outlined,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Canvas bag',
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          Text('₹1,299.00', style: AppTypography.monoSm),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.water_drop_outlined,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Water bottle',
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          Text('₹349', style: AppTypography.monoSm),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Your phone tests your app', style: AppTypography.titleLg),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Pick an app and press start. TestPilot taps, types and explores every screen like a real user.',
            style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _OnboardingSlideTwo extends StatelessWidget {
  const _OnboardingSlideTwo();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: AppSpacing.md),
          TpCard(
            color: AppColors.surface2,
            radius: AppDimensions.radiusCardLg,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const TpSeverityBadge(severity: BugSeverity.critical),
                    Text('Step 23', style: AppTypography.monoSm),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Crash on a 70-letter name in Create account',
                  style: AppTypography.titleSm,
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface1,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                    border: Border.all(color: AppColors.outline),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.play_circle_outline,
                        color: AppColors.yellow500,
                        size: 28,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'bug_23_crash.mp4',
                              style: AppTypography.monoMd,
                            ),
                            Text(
                              '13 s video + crash log',
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Bugs come with proof', style: AppTypography.titleLg),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Every bug includes a video clip, exact steps to reproduce, the crash log, and device details.',
            style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _OnboardingSlideThree extends StatelessWidget {
  const _OnboardingSlideThree();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: AppSpacing.md),
          TpCard(
            color: AppColors.surface2,
            radius: AppDimensions.radiusCardLg,
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.success.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Icon(
                    Icons.airplanemode_active,
                    color: AppColors.success,
                    size: 30,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const TpStatusBadge(
                  label: 'Offline • On-device AI active',
                  color: AppColors.success,
                ),
                const SizedBox(height: AppSpacing.md),
                const TpStatusBadge(
                  label: 'Stays on phone',
                  color: AppColors.textSecondary,
                  icon: Icons.lock_outline,
                  showDot: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Private and offline', style: AppTypography.titleLg),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'All AI runs right on your phone. Your app, test accounts, recordings, and logs never leave your device.',
            style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
