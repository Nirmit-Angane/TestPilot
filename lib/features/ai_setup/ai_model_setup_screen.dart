import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/native_bridge_service.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';
import 'services/model_manager_service.dart';

/// 18._ai_model_setup — Step 2 of 2 on-device AI model readiness & manifest check.
class AiModelSetupScreen extends StatefulWidget {
  const AiModelSetupScreen({super.key});

  @override
  State<AiModelSetupScreen> createState() => _AiModelSetupScreenState();
}

class _AiModelSetupScreenState extends State<AiModelSetupScreen> {
  late final ModelManagerService _modelManager;

  @override
  void initState() {
    super.initState();
    _modelManager = Get.isRegistered<ModelManagerService>()
        ? Get.find<ModelManagerService>()
        : Get.put<ModelManagerService>(ModelManagerService());
    unawaited(_refreshWithDeviceStorage());
    unawaited(_modelManager.fetchRemoteManifest());
  }

  Future<void> _refreshWithDeviceStorage() async {
    int? freeBytes;
    if (Get.isRegistered<NativeBridgeService>()) {
      try {
        final info = await Get.find<NativeBridgeService>().deviceInfo();
        freeBytes = info.freeStorageBytes;
      } on NativeBridgeException {
        // Ignore on host tests where native channel isn't attached.
      }
    }
    await _modelManager.refreshStatus(reportedFreeBytes: freeBytes);
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();
    const fallbackSpec = OnDeviceModelSpec.gemma4E2b;

    return Obx(() {
      final staged = _modelManager.hasStagedModel;
      final manifest = _modelManager.remoteManifestModel.value;
      final freeBytes = _modelManager.freeStorageBytes.value;
      final freeGb = freeBytes > 0
          ? '${(freeBytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB free'
          : 'Storage check pending';
      final stagedMb =
          (_modelManager.stagedModelBytes.value / (1024 * 1024))
              .toStringAsFixed(1);

      final modelTitle = manifest?.name.isNotEmpty == true
          ? manifest!.name
          : fallbackSpec.fileName;
      final runtimeLabel = manifest?.runtime.isNotEmpty == true
          ? manifest!.runtime
          : fallbackSpec.runtimeLabel;
      final targetSizeLabel = manifest != null && manifest.sizeBytes > 0
          ? '${(manifest.sizeBytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB'
          : fallbackSpec.displaySizeGb;

      final progressValue = staged
          ? 1.0
          : (_modelManager.isDownloading.value
              ? _modelManager.downloadProgress.value
              : 0.0);

      return TpScaffold(
        showBack: true,
        title: 'On-device AI',
        subtitle: 'Step 2 of 2',
        bottomBar: TpBottomActionBar(
          child: TpPrimaryButton(
            label: 'Continue to Home',
            onPressed: () {
              state.aiModelReady.value = staged;
              Get.offAllNamed<void>(AppRoutes.home);
            },
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            Text('Set up the on-device AI', style: AppTypography.titleLg),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'TestPilot can stage Gemma 4 E2B (~${fallbackSpec.displaySizeGb}, requires >= 4.0 GB free) locally, and always keeps deterministic offline rules active as fallback.',
              style: AppTypography.bodyMd,
            ),
            const SizedBox(height: AppSpacing.xl),
            TpCard(
              radius: AppDimensions.radiusCardLg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          modelTitle,
                          style: AppTypography.monoMd.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      TpStatusBadge(
                        label: staged ? 'Staged' : runtimeLabel,
                        color: staged ? AppColors.success : AppColors.yellow500,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    _modelManager.statusMessage.value,
                    style: AppTypography.bodyMd,
                  ),
                  if (manifest != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      manifest.isPlaceholder
                          ? 'Server manifest (${manifest.version}) is a placeholder — stage a local file or use offline rules.'
                          : 'Manifest v${manifest.version} · ${manifest.license}',
                      style: AppTypography.caption,
                    ),
                  ] else if (_modelManager.manifestError.value != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Offline: ${_modelManager.manifestError.value}',
                      style: AppTypography.caption,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        staged ? '$stagedMb MB staged' : 'Target: $targetSizeLabel',
                        style: AppTypography.monoSm,
                      ),
                      Text(freeGb, style: AppTypography.monoSm),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progressValue,
                      minHeight: 8,
                      backgroundColor: AppColors.surface4,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        staged ? AppColors.success : AppColors.yellow500,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      if (manifest != null && !manifest.isPlaceholder && !staged)
                        TpPrimaryButton(
                          label: _modelManager.isDownloading.value
                              ? 'Downloading…'
                              : 'Download model',
                          expand: false,
                          onPressed: _modelManager.isDownloading.value
                              ? null
                              : () async {
                                  final ok = await _modelManager
                                      .downloadManifestModel();
                                  if (ok) {
                                    state.aiModelReady.value = true;
                                  }
                                },
                        ),
                      TpSecondaryButton(
                        label: staged
                            ? 'Replace local model'
                            : 'Stage local model file',
                        expand: false,
                        onPressed: () async {
                          final ok = await _modelManager.importLocalModelFile();
                          if (ok) {
                            state.aiModelReady.value = true;
                          }
                        },
                      ),
                      if (staged)
                        OutlinedButton(
                          onPressed: () async {
                            await _modelManager.clearStagedModel();
                            state.aiModelReady.value = false;
                          },
                          child: const Text('Remove'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TpCard(
              child: Row(
                children: <Widget>[
                  const Icon(Icons.wifi, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Use Wi-Fi for future manifest downloads.',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Switch(
                    value: state.aiUseWifiOnly.value,
                    onChanged: (bool v) => state.aiUseWifiOnly.value = v,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
