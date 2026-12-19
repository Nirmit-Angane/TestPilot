import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 55._settings — Account, testing defaults, AI, GitHub, privacy, and about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      title: 'Settings',
      bottomNavIndex: 2,
      body: Obx(
        () => ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            Text('Account', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      CircleAvatar(
                        backgroundColor: AppColors.yellow500,
                        foregroundColor: AppColors.textOnYellow,
                        child: Text(
                          state.userName.value.isNotEmpty
                              ? state.userName.value.substring(0, 2).toUpperCase()
                              : 'TP',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.textOnYellow,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              state.userName.value,
                              style: AppTypography.titleSm,
                            ),
                            Text(
                              state.userEmail.value,
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                      const TpStatusBadge(
                        label: 'Free',
                        color: AppColors.textSecondary,
                        showDot: false,
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _SettingsTile(
                    label: 'Edit profile',
                    onTap: () => Get.snackbar(
                      'Profile',
                      'Signed in locally as ${state.userName.value}.',
                      snackPosition: SnackPosition.BOTTOM,
                    ),
                  ),
                  _SettingsTile(
                    label: 'Change password',
                    onTap: () => Get.toNamed<void>(AppRoutes.setNewPassword),
                  ),
                  _SettingsTile(
                    label: 'Log out',
                    textColor: AppColors.sevCritical,
                    onTap: () {
                      state.isLoggedIn.value = false;
                      Get.offAllNamed<void>(AppRoutes.welcome);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Testing', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: Column(
                children: <Widget>[
                  _SettingsTile(
                    label: 'Test defaults',
                    trailingText: '${state.stepBudget.value} steps',
                    onTap: () => Get.toNamed<void>(AppRoutes.newTest),
                  ),
                  _SettingsTile(
                    label: 'Test accounts',
                    trailingText: state.testAccount.value.isConfigured
                        ? 'Added'
                        : 'None',
                    onTap: () => Get.toNamed<void>(AppRoutes.testAccount),
                  ),
                  _SettingsTile(
                    label: 'Rotation test',
                    trailingText: state.rotationTest.value ? 'On' : 'Off',
                    onTap: () => state.rotationTest.toggle(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('AI', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: Column(
                children: <Widget>[
                  _SettingsTile(
                    label: 'On-device AI model',
                    trailingText: state.aiModelReady.value
                        ? 'Ready — 1.4 GB on NPU'
                        : 'Not downloaded',
                    onTap: () => Get.toNamed<void>(AppRoutes.aiSetup),
                  ),
                  SwitchListTile(
                    value: state.visionChecksEnabled.value,
                    onChanged: (bool v) => state.visionChecksEnabled.value = v,
                    contentPadding: EdgeInsets.zero,
                    title: Text('Vision checks', style: AppTypography.bodyLg),
                    subtitle: Text(
                      'Checks new screens for visual bugs. Uses more battery.',
                      style: AppTypography.caption,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Connections', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: _SettingsTile(
                label: 'GitHub',
                trailingText: state.githubConnected.value
                    ? 'Connected'
                    : 'Not connected',
                onTap: () => Get.toNamed<void>(
                  state.githubConnected.value
                      ? AppRoutes.githubConnected
                      : AppRoutes.connectGithub,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Privacy and storage', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    state.testRuns.isEmpty
                        ? 'Storage used 0 MB (0 tests)'
                        : 'Storage used 1.2 GB (${state.testRuns.length} tests)',
                    style: AppTypography.bodyMd,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _SettingsTile(
                    label: 'Delete tests older than 30 days',
                    onTap: () => Get.snackbar(
                      'Cleaned up',
                      'No tests older than 30 days found.',
                      snackPosition: SnackPosition.BOTTOM,
                    ),
                  ),
                  _SettingsTile(
                    label: 'Delete all data',
                    textColor: AppColors.sevCritical,
                    onTap: () {
                      state.clearHistory();
                      Get.snackbar(
                        'Deleted',
                        'All local test history cleared.',
                        snackPosition: SnackPosition.BOTTOM,
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Diagnostics & Edge states', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: Column(
                children: <Widget>[
                  _SettingsTile(
                    label: 'Edge & error states gallery',
                    onTap: () => Get.toNamed<void>(AppRoutes.edgeStates),
                  ),
                  _SettingsTile(
                    label: 'Floating overlay states (31–35)',
                    onTap: () => Get.toNamed<void>(AppRoutes.overlayPreview),
                  ),
                  _SettingsTile(
                    label: 'Permissions setup',
                    onTap: () => Get.toNamed<void>(AppRoutes.permissions),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            TpCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('About TestPilot 1.0.0', style: AppTypography.titleSm),
                  const SizedBox(height: 4),
                  Text(
                    'Made by SmoothOperator — Piyush Prajapat, Jayesh Chaudhary, Nirmit Angane',
                    style: AppTypography.bodyMd,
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

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.label,
    required this.onTap,
    this.trailingText,
    this.textColor = AppColors.textPrimary,
  });

  final String label;
  final VoidCallback onTap;
  final String? trailingText;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyLg.copyWith(color: textColor),
              ),
            ),
            if (trailingText != null) ...<Widget>[
              Text(trailingText!, style: AppTypography.caption),
              const SizedBox(width: AppSpacing.xs),
            ],
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: AppColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
