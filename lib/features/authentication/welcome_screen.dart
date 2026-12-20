import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/testpilot_logo.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 05._welcome — Setup overview and account entry screen.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: AppSpacing.md),
            const TestPilotLogo(size: 40),
            const SizedBox(height: AppSpacing.lg),
            Text("Let's set up TestPilot", style: AppTypography.titleLg),
            const SizedBox(height: AppSpacing.xs),
            Text('It takes about 2 minutes.', style: AppTypography.bodyMd),
            const SizedBox(height: AppSpacing.xl),
            const _SetupStepTile(
              number: '1',
              title: 'Allow TestPilot to read and tap screens',
            ),
            const SizedBox(height: AppSpacing.md),
            const _SetupStepTile(
              number: '2',
              title: 'Download the on-device AI model',
            ),
            const SizedBox(height: AppSpacing.md),
            const _SetupStepTile(
              number: '3',
              title: 'Pick the app you want to test',
            ),
            const SizedBox(height: AppSpacing.xl),
            const TpPrivacyNote(
              message:
                  'Your tests, recordings and test accounts always stay on this phone.',
            ),
            const SizedBox(height: AppSpacing.xl),
            TpPrimaryButton(
              label: 'Create account',
              onPressed: () => Get.toNamed<void>(AppRoutes.signUp),
            ),
            const SizedBox(height: AppSpacing.md),
            TpSecondaryButton(
              label: 'Log in',
              onPressed: () => Get.toNamed<void>(AppRoutes.login),
            ),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: TextButton(
                onPressed: () async {
                  // Local flag only — zero network calls (§3, §15.6).
                  if (Get.isRegistered<AuthService>()) {
                    await Get.find<AuthService>()
                        .setContinueWithoutAccount(true);
                  } else {
                    state.isGuestMode.value = true;
                    state.isLoggedIn.value = false;
                  }
                  Get.toNamed<void>(AppRoutes.permissions);
                },
                child: Text(
                  'Continue without an account',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.yellow500,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Center(
              child: Text(
                'An account keeps your settings and GitHub connection if you change phones.',
                textAlign: TextAlign.center,
                style: AppTypography.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetupStepTile extends StatelessWidget {
  const _SetupStepTile({required this.number, required this.title});

  final String number;
  final String title;

  @override
  Widget build(BuildContext context) {
    return TpCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md + 2,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: AppColors.surface3,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              number,
              style: AppTypography.monoMd.copyWith(
                color: AppColors.yellow500,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              title,
              style: AppTypography.bodyLg.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
