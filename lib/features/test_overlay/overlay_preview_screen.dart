import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/testpilot_logo.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// Implements all 5 floating overlay bubble states (31–35) over the target app preview:
/// 31._overlay_running, 32._overlay_bug_found, 33._overlay_crash_caught,
/// 34._overlay_paused, 35._overlay_finished.
class OverlayPreviewScreen extends StatelessWidget {
  const OverlayPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: 'Test bubble overlays',
      body: Obx(() {
        final mode = state.overlayPreviewMode.value;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            Text(
              'Floating overlay states shown over the app being tested.',
              style: AppTypography.bodyMd,
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <({OverlayPreviewMode mode, String label})>[
                (mode: OverlayPreviewMode.running, label: '31 Running'),
                (mode: OverlayPreviewMode.bugFound, label: '32 Bug found'),
                (mode: OverlayPreviewMode.crashCaught, label: '33 Crash'),
                (mode: OverlayPreviewMode.paused, label: '34 Paused'),
                (mode: OverlayPreviewMode.finished, label: '35 Finished'),
              ].map((entry) {
                final selected = mode == entry.mode;
                return ChoiceChip(
                  label: Text(entry.label),
                  selected: selected,
                  onSelected: (_) =>
                      state.overlayPreviewMode.value = entry.mode,
                  selectedColor: AppColors.yellow500,
                  backgroundColor: AppColors.surface2,
                  labelStyle: AppTypography.labelMd.copyWith(
                    color: selected
                        ? AppColors.textOnYellow
                        : AppColors.textPrimary,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.lg),
            // Target app simulated screen canvas with overlay pill anchored
            Container(
              height: 460,
              decoration: BoxDecoration(
                color: AppColors.surface0,
                borderRadius: BorderRadius.circular(AppDimensions.radiusCardLg),
                border: Border.all(color: AppColors.outline),
              ),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Stack(
                children: <Widget>[
                  if (mode == OverlayPreviewMode.crashCaught)
                    _SimulatedCrashTargetApp()
                  else
                    _SimulatedShopTargetApp(),
                  if (mode == OverlayPreviewMode.running)
                    Positioned(
                      right: 0,
                      top: 88,
                      child: Container(
                        width: AppDimensions.overlayBubbleSize,
                        height: AppDimensions.overlayBubbleSize,
                        decoration: BoxDecoration(
                          color: AppColors.surface3,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.yellow500,
                            width: 2,
                          ),
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x73000000),
                              blurRadius: 24,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: TestPilotLogo(size: 26),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _TestOverlayPill(
                      mode: mode,
                      onPauseResume: () {
                        state.overlayPreviewMode.value =
                            mode == OverlayPreviewMode.paused
                                ? OverlayPreviewMode.running
                                : OverlayPreviewMode.paused;
                      },
                      onStop: () {
                        state.overlayPreviewMode.value =
                            OverlayPreviewMode.finished;
                      },
                      onSeeReport: () => Get.toNamed<void>(AppRoutes.testReport),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _SimulatedShopTargetApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Shop', style: AppTypography.titleMd),
            const Icon(Icons.shopping_cart_outlined),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TpCard(
          child: Row(
            children: <Widget>[
              const Icon(Icons.shopping_bag_outlined),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Canvas bag', style: AppTypography.labelLg),
                    Text('₹1,299.00', style: AppTypography.monoSm),
                  ],
                ),
              ),
              const TpStatusBadge(
                label: 'Add',
                color: AppColors.textPrimary,
                showDot: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TpCard(
          child: Row(
            children: <Widget>[
              const Icon(Icons.water_drop_outlined),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Water bottle', style: AppTypography.labelLg),
                    Text('₹349', style: AppTypography.monoSm),
                  ],
                ),
              ),
              const TpStatusBadge(
                label: 'Add',
                color: AppColors.textPrimary,
                showDot: false,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SimulatedCrashTargetApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: TpCard(
        color: AppColors.surface3,
        borderColor: AppColors.sevCritical,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('BuggyShop keeps stopping', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                Text('App info', style: AppTypography.labelMd),
                const SizedBox(width: AppSpacing.lg),
                Text(
                  'Close app',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.sevCritical,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TestOverlayPill extends StatelessWidget {
  const _TestOverlayPill({
    required this.mode,
    required this.onPauseResume,
    required this.onStop,
    required this.onSeeReport,
  });

  final OverlayPreviewMode mode;
  final VoidCallback onPauseResume;
  final VoidCallback onStop;
  final VoidCallback onSeeReport;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface3,
        borderRadius: BorderRadius.circular(AppDimensions.radiusCardLg),
        border: Border.all(
          color: mode == OverlayPreviewMode.crashCaught
              ? AppColors.sevCritical
              : AppColors.outline,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (mode == OverlayPreviewMode.crashCaught)
            const HazardStripeBar(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            child: switch (mode) {
              OverlayPreviewMode.running => Row(
                  children: <Widget>[
                    const TestPilotLogo(size: 22),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Step 23 of 50', style: AppTypography.labelMd),
                          Text(
                            'Tapping Continue • 2 bugs',
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onPauseResume,
                      icon: const Icon(Icons.pause, size: 20),
                    ),
                    IconButton(
                      onPressed: onStop,
                      icon: const Icon(
                        Icons.stop,
                        size: 20,
                        color: AppColors.sevCritical,
                      ),
                    ),
                  ],
                ),
              OverlayPreviewMode.bugFound => Row(
                  children: <Widget>[
                    const TpSeverityBadge(
                      severity: BugSeverity.high,
                      customLabel: 'Bug found',
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text('23/50', style: AppTypography.monoMd),
                  ],
                ),
              OverlayPreviewMode.crashCaught => Row(
                  children: <Widget>[
                    const TpSeverityBadge(
                      severity: BugSeverity.critical,
                      customLabel: 'Crash caught',
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Restarting...',
                        style: AppTypography.labelMd,
                      ),
                    ),
                  ],
                ),
              OverlayPreviewMode.paused => Row(
                  children: <Widget>[
                    const Icon(Icons.pause_circle_outline,
                        color: AppColors.warning),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text('Paused', style: AppTypography.labelLg),
                    ),
                    TextButton(
                      onPressed: onPauseResume,
                      child: Text(
                        'Resume',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.yellow500,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onStop,
                      child: Text(
                        'Stop',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.sevCritical,
                        ),
                      ),
                    ),
                  ],
                ),
              OverlayPreviewMode.finished => Row(
                  children: <Widget>[
                    const Icon(Icons.check_circle, color: AppColors.success),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Done — 5 bugs',
                        style: AppTypography.labelLg,
                      ),
                    ),
                    TextButton(
                      onPressed: onSeeReport,
                      child: Text(
                        'See report',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.yellow500,
                        ),
                      ),
                    ),
                  ],
                ),
            },
          ),
        ],
      ),
    );
  }
}
