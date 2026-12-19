import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 15._permissions_accessibility — Guided Accessibility permission screen.
class PermissionAccessibilityScreen extends StatelessWidget {
  const PermissionAccessibilityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: 'Read and tap screens',
      bottomBar: TpBottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TpPrimaryButton(
              label: 'Open settings',
              onPressed: () {
                Get.snackbar(
                  'Android Accessibility Settings',
                  'Enable TestPilot under Downloaded apps on your device.',
                  snackPosition: SnackPosition.BOTTOM,
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TpSecondaryButton(
              label: "I've done this",
              onPressed: () {
                state.accessibilityEnabled.value = true;
                Get.back<void>();
              },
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
          const _GuidedStepRow(step: '1', text: 'Tap Open settings'),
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
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: '2. Allow restricted settings',
      bottomBar: TpBottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TpPrimaryButton(
              label: 'Open App info',
              onPressed: () {
                state.restrictedSettingsAllowed.value = true;
                Get.back<void>();
              },
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          Text(
            'On Android 13+, tap the three dots in App info to unlock accessibility.',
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
          const _GuidedStepRow(step: '1', text: 'Open TestPilot App info'),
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

/// 17._permissions_allow_bubble — Guided Display over other apps step.
class PermissionAllowBubbleScreen extends StatelessWidget {
  const PermissionAllowBubbleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: '3. Allow the test bubble',
      bottomBar: TpBottomActionBar(
        child: TpPrimaryButton(
          label: 'Open Settings',
          onPressed: () {
            state.overlayBubbleAllowed.value = true;
            Get.back<void>();
          },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          Text(
            'Let TestPilot show a small floating pill over your app so you can pause or stop anytime.',
            style: AppTypography.bodyMd,
          ),
          const SizedBox(height: AppSpacing.lg),
          TpCard(
            radius: AppDimensions.radiusCardLg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Display over other apps', style: AppTypography.titleSm),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface3,
                    borderRadius: BorderRadius.circular(
                      AppDimensions.radiusInput,
                    ),
                    border: Border.all(color: AppColors.yellow500),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Allow display over other apps',
                          style: AppTypography.labelMd,
                        ),
                      ),
                      Switch(value: true, onChanged: (_) {}),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const _GuidedStepRow(step: '1', text: 'Find TestPilot in the list'),
          const SizedBox(height: AppSpacing.sm),
          const _GuidedStepRow(
            step: '2',
            text: 'Turn on Allow display over other apps',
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
