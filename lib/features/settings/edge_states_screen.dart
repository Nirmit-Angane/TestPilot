import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 56._edge_states — Empty, error, thermal, storage, and fallback edge states.
class EdgeStatesScreen extends StatelessWidget {
  const EdgeStatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Empty, error and edge states',
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          _EdgeStateCard(
            icon: Icons.accessibility_new,
            color: AppColors.sevCritical,
            message: "Accessibility is off, so TestPilot can't test apps.",
            primaryLabel: 'Turn on',
            onPrimary: () => Get.toNamed<void>(AppRoutes.permissionAccessibility),
          ),
          _EdgeStateCard(
            icon: Icons.apps_outage,
            color: AppColors.sevHigh,
            message: "BuggyShop isn't installed on this phone.",
            primaryLabel: 'Choose another app',
            onPrimary: () => Get.toNamed<void>(AppRoutes.chooseApp),
          ),
          _EdgeStateCard(
            icon: Icons.lock_outline,
            color: AppColors.sevHigh,
            message:
                "TestPilot couldn't log in with the test account. Check the details, or this may be a bug.",
            primaryLabel: 'Edit test account',
            onPrimary: () => Get.toNamed<void>(AppRoutes.testAccount),
          ),
          const _EdgeStateCard(
            icon: Icons.open_in_browser,
            color: AppColors.info,
            message: 'The app opened Chrome. TestPilot went back.',
          ),
          const _EdgeStateCard(
            icon: Icons.thermostat,
            color: AppColors.warning,
            message: 'Phone is warm. TestPilot is slowing down to cool it.',
          ),
          _EdgeStateCard(
            icon: Icons.sd_storage_outlined,
            color: AppColors.warning,
            message: 'Less than 1 GB free. Recordings may stop early.',
            primaryLabel: 'Free up space',
            onPrimary: () => Get.toNamed<void>(AppRoutes.settings),
          ),
          _EdgeStateCard(
            icon: Icons.memory,
            color: AppColors.sevCritical,
            message:
                "The AI model didn't load. Restart TestPilot or download it again.",
            primaryLabel: 'Download again',
            onPrimary: () => Get.toNamed<void>(AppRoutes.aiSetup),
          ),
          _EdgeStateCard(
            icon: Icons.videocam_off_outlined,
            color: AppColors.warning,
            message: "Without screen recording, bugs won't have videos.",
            primaryLabel: 'Allow',
            secondaryLabel: 'Test without video',
            onPrimary: () => Get.toNamed<void>(AppRoutes.permissions),
            onSecondary: () => Get.toNamed<void>(AppRoutes.newTest),
          ),
          _EdgeStateCard(
            icon: Icons.check_circle_outline,
            color: AppColors.success,
            message: 'No bugs found in 50 steps.',
            primaryLabel: 'Run a Standard test',
            onPrimary: () => Get.toNamed<void>(AppRoutes.newTest),
          ),
        ],
      ),
    );
  }
}

class _EdgeStateCard extends StatelessWidget {
  const _EdgeStateCard({
    required this.icon,
    required this.color,
    required this.message,
    this.primaryLabel,
    this.secondaryLabel,
    this.onPrimary,
    this.onSecondary,
  });

  final IconData icon;
  final Color color;
  final String message;
  final String? primaryLabel;
  final String? secondaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: TpCard(
        borderColor: color.withValues(alpha: 0.45),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(icon, color: color, size: 22),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    message,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (primaryLabel != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TpSecondaryButton(
                      label: primaryLabel!,
                      onPressed: onPrimary,
                    ),
                  ),
                  if (secondaryLabel != null) ...<Widget>[
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TpSecondaryButton(
                        label: secondaryLabel!,
                        onPressed: onSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
