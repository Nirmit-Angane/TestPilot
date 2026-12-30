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

/// C.5 (18._ai_model_setup) — Step 2 of 2 on-device AI model setup.
class AiModelSetupScreen extends StatefulWidget {
  const AiModelSetupScreen({super.key});

  @override
  State<AiModelSetupScreen> createState() => _AiModelSetupScreenState();
}

class _AiModelSetupScreenState extends State<AiModelSetupScreen>
    with WidgetsBindingObserver {
  late final ModelManagerService _modelManager;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _modelManager = Get.isRegistered<ModelManagerService>()
        ? Get.find<ModelManagerService>()
        : Get.put<ModelManagerService>(ModelManagerService());
    unawaited(_initialize());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshWithDeviceStorage());
    }
  }

  Future<int?> _queryFreeStorageBytes() async {
    if (!Get.isRegistered<NativeBridgeService>()) return null;
    try {
      final info = await Get.find<NativeBridgeService>().deviceInfo();
      return info.freeStorageBytes;
    } on NativeBridgeException {
      return null;
    }
  }

  Future<void> _initialize() async {
    final freeBytes = await _queryFreeStorageBytes();
    await _modelManager.initializeSetup(reportedFreeBytes: freeBytes);
  }

  Future<void> _refreshWithDeviceStorage() async {
    final freeBytes = await _queryFreeStorageBytes();
    await _modelManager.refreshStatus(reportedFreeBytes: freeBytes);
  }

  String _formatSizeGb(int bytes) {
    if (bytes <= 0) return '0.00 GB';
    return '${(bytes / (1000 * 1000 * 1000)).toStringAsFixed(2)} GB';
  }

  String _formatFreeGiB(int bytes) {
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB free';
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();
    const fallbackSpec = OnDeviceModelSpec.gemma4E2b;

    return Obx(() {
      if (_modelManager.isUnsupportedDevice.value) {
        return TpScaffold(
          showBack: true,
          title: 'On-device AI',
          subtitle: 'Step 2 of 2',
          bottomBar: TpBottomActionBar(
            child: TpPrimaryButton(
              label: 'Continue in rules-only mode',
              onPressed: () {
                state.aiModelReady.value = false;
                Get.offAllNamed<void>(AppRoutes.home);
              },
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.margin),
            children: <Widget>[
              TpCard(
                child: Text(
                  ModelManagerService.unsupportedDeviceMessage,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      final ready = _modelManager.hasStagedModel;
      final manifest = _modelManager.remoteManifestModel.value;
      final freeBytes = _modelManager.freeStorageBytes.value;
      final storageTooLow = _modelManager.isStorageTooLow;
      final isDownloading = _modelManager.isDownloading.value;
      final isPaused = _modelManager.isPaused.value;
      final isVerifying = _modelManager.isVerifying.value;
      final isLoadingModel = _modelManager.isLoadingModel.value;
      final isFetching = _modelManager.isFetchingManifest.value;
      final manifestErr = _modelManager.manifestError.value;
      final downloadErr = _modelManager.downloadError.value;

      final freeGbLabel = freeBytes != null
          ? _formatFreeGiB(freeBytes)
          : 'Storage check pending';

      final modelTitle = manifest?.name.isNotEmpty == true
          ? manifest!.name
          : 'Gemma 4 E2B (LiteRT-LM)';
      final runtimeLabel = manifest?.runtime.isNotEmpty == true
          ? manifest!.runtime
          : fallbackSpec.runtimeLabel;
      final expectedBytes = _modelManager.expectedModelSizeBytes;
      final targetSizeLabel = expectedBytes > 0
          ? _formatSizeGb(expectedBytes)
          : fallbackSpec.displaySizeGb;

      final dlBytes = _modelManager.downloadedBytes.value;
      final progressValue = ready
          ? 1.0
          : (isVerifying || isLoadingModel
              ? null
              : _modelManager.downloadProgress.value.clamp(0.0, 1.0));
      final pct = ((_modelManager.downloadProgress.value) * 100)
          .clamp(0, 100)
          .round();

      final badgeLabel = ready
          ? 'Model ready'
          : (isVerifying
              ? 'Verifying'
              : (isLoadingModel
                  ? 'Loading'
                  : (isDownloading
                      ? '$pct%'
                      : (isPaused ? 'Paused' : runtimeLabel))));
      final badgeColor = ready
          ? AppColors.success
          : (downloadErr != null
              ? AppColors.sevCritical
              : AppColors.yellow500);

      final hasActiveError = downloadErr != null || manifestErr != null;
      final errorText = downloadErr ?? manifestErr;
      final canStartDownload = !ready &&
          !isDownloading &&
          !isVerifying &&
          !isLoadingModel &&
          !storageTooLow &&
          manifest != null &&
          !manifest.isPlaceholder;

      return TpScaffold(
        showBack: true,
        title: 'On-device AI',
        subtitle: 'Step 2 of 2',
        bottomBar: TpBottomActionBar(
          child: TpPrimaryButton(
            label: ready ? 'Continue to Home' : 'Continue in rules-only mode',
            onPressed: () {
              state.aiModelReady.value = ready;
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
              'TestPilot downloads Gemma 4 E2B once (about 2.5 GB, requires at least 4 GB free). After that, tests run offline — and rules-only mode always works without it.',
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
                      const SizedBox(width: AppSpacing.sm),
                      TpStatusBadge(
                        label: badgeLabel,
                        color: badgeColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    ready ? 'Model ready' : _modelManager.statusMessage.value,
                    style: AppTypography.bodyMd.copyWith(
                      color: ready
                          ? AppColors.success
                          : AppColors.textPrimary,
                      fontWeight: ready ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  if (manifest != null && !manifest.isPlaceholder) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Version ${manifest.version} · ${manifest.license}',
                      style: AppTypography.caption,
                    ),
                  ],
                  if (isDownloading) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Downloading in background notification — safe to leave the app.',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        ready
                            ? '${_formatSizeGb(_modelManager.stagedModelBytes.value)} ready'
                            : (isDownloading || isPaused)
                                ? '${_formatSizeGb(dlBytes)} / $targetSizeLabel ($pct%)'
                                : 'Size: ~$targetSizeLabel · Needs 4 GB free',
                        style: AppTypography.monoSm,
                      ),
                      Text(
                        freeGbLabel,
                        style: AppTypography.monoSm.copyWith(
                          color: storageTooLow
                              ? AppColors.sevCritical
                              : AppColors.textSecondary,
                        ),
                      ),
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
                        ready
                            ? AppColors.success
                            : (downloadErr != null
                                ? AppColors.sevCritical
                                : AppColors.yellow500),
                      ),
                    ),
                  ),
                  if (storageTooLow) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.sevCritical.withValues(alpha: 0.14),
                        borderRadius:
                            BorderRadius.circular(AppDimensions.radiusInput),
                        border: Border.all(
                          color: AppColors.sevCritical.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.sd_storage_outlined,
                            color: AppColors.sevCritical,
                            size: 20,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Need at least 4 GB free. Free up storage before downloading, or continue in rules-only mode.',
                              style: AppTypography.caption.copyWith(
                                color: AppColors.sevCritical,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (hasActiveError && errorText != null && !ready) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.12),
                        borderRadius:
                            BorderRadius.circular(AppDimensions.radiusInput),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Icon(
                            Icons.error_outline,
                            color: AppColors.warning,
                            size: 20,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              errorText,
                              style: AppTypography.caption.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      if (isDownloading)
                        TpSecondaryButton(
                          label: 'Pause',
                          expand: false,
                          onPressed: () => _modelManager.pauseDownload(),
                        )
                      else if (canStartDownload)
                        TpPrimaryButton(
                          label: hasActiveError
                              ? 'Retry'
                              : (isPaused ? 'Resume' : 'Download model'),
                          expand: false,
                          onPressed: () async {
                            final ok = await _modelManager.downloadManifestModel();
                            if (ok) {
                              state.aiModelReady.value = true;
                            }
                          },
                        )
                      else if (hasActiveError && !ready && !storageTooLow)
                        TpPrimaryButton(
                          label: isFetching ? 'Checking…' : 'Retry',
                          expand: false,
                          onPressed: isFetching
                              ? null
                              : () async {
                                  final ok = await _modelManager.retryDownload();
                                  if (ok) {
                                    state.aiModelReady.value = true;
                                  }
                                },
                        ),
                      if (!isDownloading && !isVerifying && !isLoadingModel)
                        TpSecondaryButton(
                          label: ready
                              ? 'Replace local model'
                              : 'Stage local model file',
                          expand: false,
                          onPressed: () async {
                            final ok =
                                await _modelManager.importLocalModelFile();
                            if (ok) {
                              state.aiModelReady.value = true;
                            }
                          },
                        ),
                      if (ready)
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
              color: AppColors.surface3,
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.offline_bolt_outlined,
                    color: AppColors.yellow500,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Rules-only mode is always built in — TestPilot can explore apps and catch crashes even without downloading the AI model.',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TpCard(
              child: Row(
                children: <Widget>[
                  const Icon(Icons.wifi, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Use Wi-Fi for model downloads.',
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
