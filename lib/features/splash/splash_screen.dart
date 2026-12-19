import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/testpilot_logo.dart';

/// 01._splash — Branded crash-test target splash screen.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.autoNavigate = true});

  /// Disabled in unit/widget tests that inspect the splash state directly.
  final bool autoNavigate;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progressController;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
      value: 0.65,
    );

    if (widget.autoNavigate) {
      _progressController.forward(from: 0.25);
      Future<void>.delayed(const Duration(milliseconds: 1500), () {
        if (!mounted) return;
        Get.offAllNamed<void>(AppRoutes.onboarding);
      });
    }
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.surface1,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.margin),
            child: Column(
              children: <Widget>[
                const Spacer(),
                const TestPilotLogo(size: 96),
                const SizedBox(height: AppSpacing.lg),
                Text('TestPilot', style: AppTypography.displayMd),
                const SizedBox(height: AppSpacing.lg),
                AnimatedBuilder(
                  animation: _progressController,
                  builder: (BuildContext context, Widget? child) {
                    return Container(
                      width: 120,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.surface3,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: _progressController.value.clamp(0.1, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.yellow500,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
                  child: Text(
                    'AI tester on your phone',
                    style: AppTypography.bodyMd,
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
