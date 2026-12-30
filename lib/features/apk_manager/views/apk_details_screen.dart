import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/services/testpilot_state_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/widgets/tp_badges.dart';
import '../../../shared/widgets/tp_buttons.dart';
import '../../../shared/widgets/tp_cards.dart';
import '../../../shared/widgets/tp_scaffold.dart';
import '../controllers/apk_manager_controller.dart';

/// Module A — APK Details screen displaying metadata, size, and install state.
class ApkDetailsScreen extends StatefulWidget {
  const ApkDetailsScreen({super.key});

  @override
  State<ApkDetailsScreen> createState() => _ApkDetailsScreenState();
}

class _ApkDetailsScreenState extends State<ApkDetailsScreen>
    with WidgetsBindingObserver {
  final controller = Get.find<ApkManagerController>();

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

  // Back from the Android installer: check whether the app is there now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    final apk = controller.selectedApk.value;
    if (lifecycle == AppLifecycleState.resumed &&
        apk != null &&
        !apk.isInstalled) {
      controller.inspectApkPath(apk.filePath);
    }
  }

  void _continue() {
    final apk = controller.selectedApk.value!;
    Get.find<TestPilotStateService>().selectedApp.value = TargetApp(
      id: apk.packageName,
      name: apk.appName,
      packageName: apk.packageName,
      version: apk.versionName,
      isDebug: false,
    );
    Get.toNamed<void>(AppRoutes.newTest);
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'APK details',
      bottomBar: TpBottomActionBar(
        child: Obx(() {
          final apk = controller.selectedApk.value;
          if (apk == null) return const SizedBox.shrink();

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!apk.isInstalled) ...<Widget>[
                TpSecondaryButton(
                  label: 'Install APK (user approval)',
                  icon: Icons.install_mobile,
                  onPressed: controller.installSelectedApk,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              // Only an installed app can be tested.
              TpPrimaryButton(
                label: 'Continue',
                onPressed: apk.isInstalled ? _continue : null,
              ),
            ],
          );
        }),
      ),
      body: Obx(() {
        final apk = controller.selectedApk.value;
        final warning = controller.nativeWarning.value;
        final error = controller.errorMessage.value;

        if (apk == null) {
          return Center(
            child: Text('No APK selected.', style: AppTypography.bodyMd),
          );
        }

        Widget iconWidget = const Icon(
          Icons.android,
          color: AppColors.yellow500,
          size: 32,
        );
        if (apk.iconBase64 != null && apk.iconBase64!.isNotEmpty) {
          try {
            final bytes = base64Decode(apk.iconBase64!);
            iconWidget = Image.memory(bytes, width: 44, height: 44);
          } on FormatException {
            // Keep fallback Android icon.
          }
        }

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            TpCard(
              radius: AppDimensions.radiusCardLg,
              child: Row(
                children: <Widget>[
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.surface3,
                      borderRadius: BorderRadius.circular(
                        AppDimensions.radiusThumbnail,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: iconWidget,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(apk.appName, style: AppTypography.titleMd),
                        const SizedBox(height: 2),
                        Text(apk.packageName, style: AppTypography.monoSm),
                      ],
                    ),
                  ),
                  TpStatusBadge(
                    label: apk.isInstalled ? 'Installed' : 'Not installed',
                    color: apk.isInstalled
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TpCard(
              child: Column(
                children: <Widget>[
                  _MetaRow(label: 'Version', value: apk.versionName),
                  const Divider(height: 20),
                  _MetaRow(
                    label: 'Minimum SDK',
                    value: apk.minSdk > 0 ? 'API ${apk.minSdk}' : 'Pending native check',
                  ),
                  const Divider(height: 20),
                  _MetaRow(label: 'APK size', value: apk.formattedSize),
                ],
              ),
            ),
            if (warning != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              TpCard(
                borderColor: AppColors.warning.withValues(alpha: 0.55),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.info_outline,
                      color: AppColors.warning,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(warning, style: AppTypography.bodyMd),
                    ),
                  ],
                ),
              ),
            ],
            if (error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              TpCard(
                borderColor: AppColors.sevCritical,
                child: Text(
                  error,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.sevCritical,
                  ),
                ),
              ),
            ],
          ],
        );
      }),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 112,
          child: Text(label, style: AppTypography.caption),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTypography.monoSm.copyWith(color: AppColors.textPrimary),
          ),
        ),
      ],
    );
  }
}
