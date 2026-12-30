import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 14._permissions_setup — Step 1 of 2 permissions checklist.
class PermissionsSetupScreen extends StatelessWidget {
  const PermissionsSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return Obx(() {
      final doneCount = state.neededPermissionsDoneCount;

      return TpScaffold(
        showBack: true,
        title: 'Permissions',
        subtitle: 'Step 1 of 2',
        bottomBar: TpBottomActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '$doneCount of 3 needed permissions done',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TpPrimaryButton(
                label: 'Continue',
                onPressed: () => Get.toNamed<void>(AppRoutes.aiSetup),
              ),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            Text(
              'TestPilot needs these to test your apps. Each one says why.',
              style: AppTypography.bodyMd,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Needed', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            _PermissionRow(
              icon: Icons.accessibility_new,
              title: 'Read and tap screens',
              description: 'So TestPilot can see buttons and tap them.',
              granted: state.accessibilityEnabled.value,
              onTap: () => Get.toNamed<void>(AppRoutes.permissionAccessibility),
            ),
            const SizedBox(height: AppSpacing.sm),
            _PermissionRow(
              icon: Icons.verified_user_outlined,
              title: 'Allow restricted settings',
              description:
                  'Android asks for this for apps outside Play Store.',
              granted: state.restrictedSettingsAllowed.value,
              onTap: () =>
                  Get.toNamed<void>(AppRoutes.permissionRestrictedSettings),
            ),
            const SizedBox(height: AppSpacing.sm),
            _PermissionRow(
              icon: Icons.picture_in_picture_alt_outlined,
              title: 'Show the test bubble',
              description: 'Shows what TestPilot is doing while it tests.',
              granted: state.overlayBubbleAllowed.value,
              onTap: () => Get.toNamed<void>(AppRoutes.permissionAllowBubble),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Optional', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            _PermissionRow(
              icon: Icons.screen_share_outlined,
              title: 'Record the screen',
              description: 'Saves a video of every bug.',
              granted: state.screenRecordAllowed.value,
              isOptional: true,
              onTap: () => state.screenRecordAllowed.toggle(),
            ),
            const SizedBox(height: AppSpacing.sm),
            _PermissionRow(
              icon: Icons.notifications_none,
              title: 'Notifications',
              description: 'Tells you when a test finishes.',
              granted: state.notificationsAllowed.value,
              isOptional: true,
              onTap: () => state.notificationsAllowed.toggle(),
            ),
            const SizedBox(height: AppSpacing.sm),
            _PermissionRow(
              icon: Icons.battery_saver_outlined,
              title: 'Unrestricted battery',
              description: 'Keeps long tests running smoothly.',
              granted: state.unrestrictedBattery.value,
              isOptional: true,
              onTap: () => state.unrestrictedBattery.toggle(),
            ),
          ],
        ),
      );
    });
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.description,
    required this.granted,
    required this.onTap,
    this.isOptional = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool granted;
  final VoidCallback onTap;
  final bool isOptional;

  @override
  Widget build(BuildContext context) {
    return TpCard(
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Icon(
            icon,
            size: 22,
            color: granted ? AppColors.success : AppColors.yellow500,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppTypography.labelLg),
                const SizedBox(height: 2),
                Text(description, style: AppTypography.bodyMd),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (granted)
            const TpStatusBadge(
              label: 'Done',
              color: AppColors.success,
              icon: Icons.check,
            )
          else
            TpStatusBadge(
              label: isOptional ? 'Optional' : 'Set up',
              color: isOptional
                  ? AppColors.textTertiary
                  : AppColors.yellow500,
              showDot: false,
            ),
        ],
      ),
    );
  }
}
