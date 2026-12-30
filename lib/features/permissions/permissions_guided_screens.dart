import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 15._permissions_accessibility — Guided Accessibility permission screen.
class PermissionAccessibilityScreen extends StatefulWidget {
  const PermissionAccessibilityScreen({super.key});

  @override
  State<PermissionAccessibilityScreen> createState() =>
      _PermissionAccessibilityScreenState();
}

class _PermissionAccessibilityScreenState
    extends State<PermissionAccessibilityScreen> with WidgetsBindingObserver {
  final _state = Get.find<TestPilotStateService>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from Android Settings: leave only if Android says it is on.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state != AppLifecycleState.resumed) return;
    await _state.refreshPermissions();
    if (mounted && _state.accessibilityEnabled.value) Get.back<void>();
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Read and tap screens',
      bottomBar: TpBottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TpPrimaryButton(
              label: 'Open Accessibility settings',
              onPressed: _state.openAccessibilitySettings,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Get.toNamed<void>(
                AppRoutes.permissionRestrictedSettings,
              ),
              child: const Text('Blocked by Android?'),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          Text(
            '1. Turn on TestPilot in Accessibility',
            style: AppTypography.titleMd,
          ),
          const SizedBox(height: AppSpacing.lg),
          TpCard(
            color: AppColors.surface2,
            radius: AppDimensions.radiusCardLg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.arrow_back, size: 16),
                    const SizedBox(width: AppSpacing.sm),
                    Text('Accessibility', style: AppTypography.titleSm),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Downloaded apps', style: AppTypography.caption),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface3,
                    borderRadius: BorderRadius.circular(
                      AppDimensions.radiusInput,
                    ),
                    border: Border.all(color: AppColors.yellow500, width: 1.5),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.accessibility_new,
                        color: AppColors.yellow500,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('TestPilot', style: AppTypography.labelLg),
                            Text(
                              'Tap here, then turn on',
                              style: AppTypography.caption.copyWith(
                                color: AppColors.yellow500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward, color: AppColors.yellow500),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface1,
                    borderRadius: BorderRadius.circular(
                      AppDimensions.radiusInput,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text('TalkBack', style: AppTypography.bodyMd),
                      Text('Off', style: AppTypography.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const _GuidedStepRow(step: '1', text: 'Tap Open Accessibility settings'),
          const SizedBox(height: AppSpacing.sm),
          const _GuidedStepRow(
            step: '2',
            text: 'Find TestPilot under Downloaded apps',
          ),
          const SizedBox(height: AppSpacing.sm),
          const _GuidedStepRow(step: '3', text: 'Turn it on'),
        ],
      ),
    );
  }
}

/// 16._permissions_restricted_settings — Guided Android 13+ restricted settings.
class PermissionRestrictedSettingsScreen extends StatelessWidget {
  const PermissionRestrictedSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Allow restricted settings',
      bottomBar: TpBottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TpPrimaryButton(
              label: 'Back',
              onPressed: () => Get.back<void>(),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          Text(
            'Only needed if Android says the TestPilot setting is restricted.',
            style: AppTypography.bodyMd,
          ),
          const SizedBox(height: AppSpacing.lg),
          TpCard(
            radius: AppDimensions.radiusCardLg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.arrow_back, size: 16),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text('App info', style: AppTypography.titleSm),
                    ),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.yellow500.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.yellow500),
                      ),
                      child: const Icon(
                        Icons.more_vert,
                        size: 18,
                        color: AppColors.yellow500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface3,
                      borderRadius: BorderRadius.circular(
                        AppDimensions.radiusInput,
                      ),
                      border: Border.all(color: AppColors.yellow500),
                    ),
                    child: Text(
                      'Allow restricted settings',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.yellow500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const _GuidedStepRow(step: '1', text: 'Long-press the TestPilot icon, then tap App info'),
          const SizedBox(height: AppSpacing.sm),
          const _GuidedStepRow(
            step: '2',
            text: 'Tap the ⋮ menu in the top right',
          ),
          const SizedBox(height: AppSpacing.sm),
          const _GuidedStepRow(
            step: '3',
            text: 'Tap Allow restricted settings',
          ),
        ],
      ),
    );
  }
}

class _GuidedStepRow extends StatelessWidget {
  const _GuidedStepRow({required this.step, required this.text});

  final String step;
  final String text;

  @override
  Widget build(BuildContext context) {
    return TpCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(
              color: AppColors.surface3,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              step,
              style: AppTypography.monoSm.copyWith(
                color: AppColors.yellow500,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              text,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
