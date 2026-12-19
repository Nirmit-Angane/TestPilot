import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 36._otp_pause — Paused waiting for developer to enter a live OTP code.
class OtpPauseScreen extends StatelessWidget {
  const OtpPauseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: 'Verify phone',
      bottomBar: TpBottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TpPrimaryButton(
              label: 'Continue test',
              onPressed: () {
                state.liveOtpPaused.value = false;
                Get.back<void>();
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TpSecondaryButton(
              label: 'Skip this screen',
              onPressed: () {
                state.liveOtpPaused.value = false;
                Get.back<void>();
              },
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const TpStatusBadge(
                  label: 'Waiting for you',
                  color: AppColors.yellow500,
                ),
                Text('1:43 left', style: AppTypography.monoMd),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            TpCard(
              radius: AppDimensions.radiusCardLg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Enter 6-digit code', style: AppTypography.titleMd),
                  const SizedBox(height: 4),
                  Text('Sent to +91 ••••• 4821', style: AppTypography.monoSm),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List<Widget>.generate(6, (int i) {
                      return Container(
                        width: 42,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.surface1,
                          borderRadius: BorderRadius.circular(
                            AppDimensions.radiusInput,
                          ),
                          border: Border.all(
                            color: i == 0
                                ? AppColors.yellow500
                                : AppColors.outline,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text('•', style: AppTypography.titleMd),
                      );
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'The app is asking for a code. Type it in the app, then tap Continue.',
              style: AppTypography.bodyLg.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
