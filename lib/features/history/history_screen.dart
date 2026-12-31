import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/plain_text.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 54._history — Searchable, filterable, date-grouped test history.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchCtrl = TextEditingController();
  bool _onlyCritical = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      title: 'History',
      bottomNavIndex: 1,
      body: Obx(() {
        final query = _searchCtrl.text.trim().toLowerCase();
        final filtered = state.testRuns.where((TestRunRecord run) {
          if (_onlyCritical && !run.hasCritical) return false;
          if (query.isNotEmpty) {
            return run.app.name.toLowerCase().contains(query) ||
                run.goal.toLowerCase().contains(query);
          }
          return true;
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            TpSearchField(
              controller: _searchCtrl,
              hintText: 'Search tests or apps',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  FilterChip(
                    label: const Text('All apps ▾'),
                    selected: !_onlyCritical,
                    onSelected: (_) => setState(() => _onlyCritical = false),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilterChip(
                    label: const Text('Has critical bugs'),
                    selected: _onlyCritical,
                    onSelected: (bool v) => setState(() => _onlyCritical = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (filtered.isEmpty)
              TpCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Center(
                  child: Text(
                    'No matching test runs.',
                    style: AppTypography.bodyMd,
                  ),
                ),
              )
            else
              ...filtered.map((TestRunRecord run) {
                final bugText = run.resultLabel;
                final bugColor = run.passed
                    ? AppColors.success
                    : (run.didNotRun
                          ? AppColors.warning
                          : AppColors.sevCritical);

                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: TpCard(
                    onTap: () {
                      state.selectedRunId.value = run.id;
                      Get.toNamed<void>(AppRoutes.testReport);
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: <Widget>[
                              Text(run.dateLabel, style: AppTypography.caption),
                              TpStatusBadge(label: bugText, color: bugColor),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${run.app.name} ${run.app.version}',
                          style: AppTypography.titleSm,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${run.modeLabel} • ${run.durationLabel} • ${plural(run.stepsCompleted, 'step')}',
                          style: AppTypography.monoSm,
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      }),
    );
  }
}
