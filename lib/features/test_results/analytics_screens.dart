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

/// 46._possible_bug_review — Review AI-flagged anomaly and confirm or dismiss.
class PossibleBugReviewScreen extends StatelessWidget {
  const PossibleBugReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();
    final run = state.activeReportRun;
    final possible = run?.possibleBugs.isNotEmpty == true
        ? run!.possibleBugs.first
        : null;

    return TpScaffold(
      showBack: true,
      title: 'Possible bug',
      bottomBar: TpBottomActionBar(
        child: Row(
          children: <Widget>[
            Expanded(
              child: TpSecondaryButton(
                label: 'Dismiss',
                onPressed: () {
                  Get.back<void>();
                  Get.snackbar(
                    'Dismissed',
                    'Marked as expected behavior.',
                    snackPosition: SnackPosition.BOTTOM,
                  );
                },
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: TpPrimaryButton(
                label: 'Confirm as bug',
                onPressed: () {
                  Get.back<void>();
                  Get.snackbar(
                    'Confirmed',
                    'Promoted to confirmed bug list.',
                    snackPosition: SnackPosition.BOTTOM,
                  );
                },
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          Row(
            children: <Widget>[
              const TpSeverityBadge(severity: BugSeverity.possible),
              const SizedBox(width: AppSpacing.sm),
              TpAiChip(
                label: 'AI ${possible?.confidencePercent ?? 80}% sure',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            possible?.title ?? "Cart badge didn't change",
            style: AppTypography.titleLg,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: TpCard(
                  borderColor: AppColors.success.withValues(alpha: 0.45),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Expected',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        possible?.expectedSummary ??
                            'Cart badge goes from 0 to 1',
                        style: AppTypography.bodyMd,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const TpStatusBadge(
                        label: 'Cart: 1',
                        color: AppColors.success,
                        icon: Icons.shopping_cart,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TpCard(
                  borderColor: AppColors.sevPossible.withValues(alpha: 0.65),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Actual',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.sevPossible,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        possible?.actualSummary ?? 'Cart badge stayed at 0',
                        style: AppTypography.bodyMd,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const TpStatusBadge(
                        label: 'Cart: 0',
                        color: AppColors.sevPossible,
                        icon: Icons.shopping_cart_outlined,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Steps', style: AppTypography.titleSm),
          const SizedBox(height: AppSpacing.sm),
          ...(possible?.steps ??
                  const <String>[
                    'Open BuggyShop',
                    'Open Shop',
                    'Tap Add on Canvas bag',
                    'Check top-right cart icon badge',
                  ])
              .asMap()
              .entries
              .map((MapEntry<int, String> e) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: TpCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm + 2,
                ),
                child: Text(
                  '${e.key + 1}. ${e.value}',
                  style: AppTypography.monoMd,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// 47._screen_map — Explored screen graph & unreached nodes.
class ScreenMapScreen extends StatelessWidget {
  const ScreenMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Screen map',
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          Row(
            children: const <Widget>[
              Expanded(
                child: TpCard(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Text('14 Screens', textAlign: TextAlign.center),
                ),
              ),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TpCard(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Text('31 Paths', textAlign: TextAlign.center),
                ),
              ),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TpCard(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Text('2 Not reached', textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          TpCard(
            radius: AppDimensions.radiusCardLg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _GraphNode(title: 'Login', status: 'Entry', color: AppColors.info),
                const _GraphEdge(label: 'log in →'),
                _GraphNode(
                  title: 'Home',
                  status: 'Visited',
                  color: AppColors.success,
                ),
                const _GraphEdge(label: 'tap Create ↓ • tap Shop ↓ • tap Profile ↓'),
                Row(
                  children: const <Widget>[
                    Expanded(
                      child: _GraphNode(
                        title: 'Create account',
                        status: 'Crash',
                        color: AppColors.sevCritical,
                      ),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _GraphNode(
                        title: 'Shop',
                        status: 'Visited',
                        color: AppColors.success,
                      ),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _GraphNode(
                        title: 'Profile',
                        status: 'Medium',
                        color: AppColors.sevMedium,
                      ),
                    ),
                  ],
                ),
                const _GraphEdge(label: 'tap Cart ↓'),
                _GraphNode(title: 'Cart', status: 'Visited', color: AppColors.success),
                const _GraphEdge(label: 'not reached ↓'),
                Row(
                  children: const <Widget>[
                    Expanded(
                      child: _GraphNode(
                        title: 'Checkout',
                        status: 'High',
                        color: AppColors.sevHigh,
                      ),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _GraphNode(
                        title: 'Order history',
                        status: 'Unreached',
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GraphNode extends StatelessWidget {
  const _GraphNode({
    required this.title,
    required this.status,
    required this.color,
  });

  final String title;
  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface1,
        borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: AppTypography.labelMd),
          const SizedBox(height: 2),
          Text(
            status,
            style: AppTypography.caption.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _GraphEdge extends StatelessWidget {
  const _GraphEdge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Text(label, style: AppTypography.monoSm),
    );
  }
}

/// 48._performance — On-device step timing, NPU/GPU, thermal, and battery metrics.
class PerformanceScreen extends StatelessWidget {
  const PerformanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Performance',
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          TpCard(
            radius: AppDimensions.radiusCardLg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Average time per step', style: AppTypography.bodyMd),
                const SizedBox(height: 4),
                Text('2.8 s', style: AppTypography.displayMd),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: const <Widget>[
                    Expanded(
                      child: _PerfSlice(label: 'Reading', value: '0.7 s'),
                    ),
                    Expanded(
                      child: _PerfSlice(label: 'AI', value: '1.5 s'),
                    ),
                    Expanded(
                      child: _PerfSlice(label: 'Action', value: '0.6 s'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const _PerfDetailTile(
            title: 'AI speed',
            subtitle: 'Runs on NPU',
            value: '18 tokens/s',
          ),
          const SizedBox(height: AppSpacing.sm),
          const _PerfDetailTile(
            title: 'Vision checks',
            subtitle: 'Runs on GPU',
            value: '9 screens',
          ),
          const SizedBox(height: AppSpacing.sm),
          const _PerfDetailTile(
            title: 'Model load time',
            subtitle: 'Cold start on device',
            value: '6.4 s',
          ),
          const SizedBox(height: AppSpacing.sm),
          const _PerfDetailTile(
            title: 'Temperature',
            subtitle: 'During test run',
            value: '34 °C → 39 °C',
          ),
          const SizedBox(height: AppSpacing.sm),
          const _PerfDetailTile(
            title: 'Battery used',
            subtitle: 'Measured on this phone during this test',
            value: '3%',
          ),
        ],
      ),
    );
  }
}

class _PerfSlice extends StatelessWidget {
  const _PerfSlice({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppTypography.caption),
        Text(value, style: AppTypography.monoMd),
      ],
    );
  }
}

class _PerfDetailTile extends StatelessWidget {
  const _PerfDetailTile({
    required this.title,
    required this.subtitle,
    required this.value,
  });

  final String title;
  final String subtitle;
  final String value;

  @override
  Widget build(BuildContext context) {
    return TpCard(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppTypography.labelLg),
                Text(subtitle, style: AppTypography.caption),
              ],
            ),
          ),
          Text(value, style: AppTypography.monoMd),
        ],
      ),
    );
  }
}
