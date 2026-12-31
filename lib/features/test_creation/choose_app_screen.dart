import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 22._choose_an_app — Select an installed app to test.
class ChooseAppScreen extends StatefulWidget {
  const ChooseAppScreen({super.key});

  @override
  State<ChooseAppScreen> createState() => _ChooseAppScreenState();
}

class _ChooseAppScreenState extends State<ChooseAppScreen> {
  final _searchCtrl = TextEditingController();
  String _filter = 'All';
  bool _showSystemApps = false;

  @override
  void initState() {
    super.initState();
    unawaited(Get.find<TestPilotStateService>().refreshInstalledApps());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: 'Choose an app',
      body: Obx(() {
        final query = _searchCtrl.text.trim().toLowerCase();
        final filtered = state.installedApps.where((TargetApp app) {
          if (!_showSystemApps && app.isSystem) return false;
          if (_filter == 'Debug builds' && !app.isDebug) return false;
          if (_filter == 'Recently tested' && app.lastTestedLabel == 'Never') {
            return false;
          }
          if (query.isNotEmpty) {
            return app.name.toLowerCase().contains(query) ||
                app.packageName.toLowerCase().contains(query);
          }
          return true;
        }).toList();

        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.margin,
                AppSpacing.sm,
                AppSpacing.margin,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TpSearchField(
                    controller: _searchCtrl,
                    hintText: 'Search installed apps',
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <String>[
                        'All',
                        'Debug builds',
                        'Recently tested',
                      ].map((String label) {
                        final selected = _filter == label;
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: ChoiceChip(
                            label: Text(label),
                            selected: selected,
                            onSelected: (_) => setState(() => _filter = label),
                            selectedColor: AppColors.yellow500,
                            backgroundColor: AppColors.surface2,
                            labelStyle: AppTypography.labelMd.copyWith(
                              color: selected
                                  ? AppColors.textOnYellow
                                  : AppColors.textPrimary,
                            ),
                            side: const BorderSide(color: AppColors.outline),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppDimensions.radiusChip,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: state.isLoadingInstalledApps.value && filtered.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(AppSpacing.margin),
                          children: <Widget>[
                            TpCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'No apps found',
                                    style: AppTypography.titleSm,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Import an APK file directly or refresh the installed app list.',
                                    style: AppTypography.bodyMd,
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  TpPrimaryButton(
                                    label: 'Import APK',
                                    icon: Icons.upload_file,
                                    onPressed: () =>
                                        Get.toNamed<void>(AppRoutes.apkImport),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  TpSecondaryButton(
                                    label: 'Refresh installed apps',
                                    onPressed: () =>
                                        state.refreshInstalledApps(),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.margin,
                ),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                itemBuilder: (BuildContext context, int index) {
                  final app = filtered[index];
                  return TpCard(
                    onTap: () {
                      state.selectedApp.value = app;
                      Get.toNamed<void>(AppRoutes.newTest);
                    },
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.surface3,
                            borderRadius: BorderRadius.circular(
                              AppDimensions.radiusThumbnail,
                            ),
                          ),
                          child: Icon(
                            switch (app.iconKey) {
                              'fitness' => Icons.monitor_heart_outlined,
                              'notes' => Icons.edit_note,
                              'wallet' => Icons.account_balance_wallet_outlined,
                              'system' => Icons.settings_applications_outlined,
                              _ => Icons.shopping_bag_outlined,
                            },
                            color: AppColors.yellow500,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Wrap(
                                spacing: AppSpacing.sm,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  Text(
                                    '${app.name} ${app.version}',
                                    style: AppTypography.labelLg,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (app.isDebug)
                                    const TpStatusBadge(
                                      label: 'Debug',
                                      color: AppColors.info,
                                      showDot: false,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                app.packageName,
                                style: AppTypography.monoSm,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        // Capped, so large text cannot squeeze out the name.
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 96),
                          child: Text(
                            app.lastTestedLabel,
                            style: AppTypography.caption,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.margin,
                vertical: AppSpacing.sm,
              ),
              decoration: const BoxDecoration(
                color: AppColors.surface0,
                border: Border(top: BorderSide(color: AppColors.surface4)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Show system apps',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Switch(
                    value: _showSystemApps,
                    onChanged: (bool v) => setState(() => _showSystemApps = v),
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
