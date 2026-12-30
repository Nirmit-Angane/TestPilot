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
class PermissionsSetupScreen extends StatefulWidget {
  const PermissionsSetupScreen({super.key});

  @override
  State<PermissionsSetupScreen> createState() => _PermissionsSetupScreenState();
}

class _PermissionsSetupScreenState extends State<PermissionsSetupScreen>
    with WidgetsBindingObserver {
  final state = Get.find<TestPilotStateService>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    state.refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) state.refreshPermissions();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final on = state.accessibilityEnabled.value;

      return TpScaffold(
        showBack: true,
        title: 'Permissions',
        subtitle: 'Step 1 of 2',
        bottomBar: TpBottomActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                on ? 'Accessibility is on' : 'Accessibility is off',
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
              'TestPilot needs this to test your apps.',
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
            TpCard(
              onTap: () =>
                  Get.toNamed<void>(AppRoutes.permissionRestrictedSettings),
              child: Text(
                'Android blocked the setting? Allow restricted settings',
                style: AppTypography.bodyMd,
              ),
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
  });

  final IconData icon;
  final String title;
  final String description;
  final bool granted;
  final VoidCallback onTap;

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
            const TpStatusBadge(
              label: 'Set up',
              color: AppColors.yellow500,
              showDot: false,
            ),
        ],
      ),
    );
  }
}
