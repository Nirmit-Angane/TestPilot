import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show IntPtr, sizeOf;
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:get/get.dart' hide Response;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/env.dart';
import '../../../core/models/backend_models.dart';
import '../../../core/models/qa_models.dart';
import '../../../core/network/api_error.dart';
import '../../../core/services/native_bridge_service.dart';
import '../../../core/services/public_api_service.dart';
import '../../../core/services/testpilot_state_service.dart';
import '../../../engine/ai/ai_service.dart';

/// Descriptor for the default on-device LiteRT-LM model candidate.
class OnDeviceModelSpec {
  const OnDeviceModelSpec({
    required this.id,
    required this.fileName,
    required this.displaySizeGb,
    required this.expectedSizeBytes,
    required this.minFreeStorageBytes,
    required this.runtimeLabel,
  });

  final String id;
  final String fileName;
  final String displaySizeGb;
  final int expectedSizeBytes;
  final int minFreeStorageBytes;
  final String runtimeLabel;

  /// Gemma 4 E2B (~2.5 GB, requires >= 4 GB free storage).
  static const OnDeviceModelSpec gemma4E2b = OnDeviceModelSpec(
    id: 'decision-llm',
    fileName: 'gemma-4-E2B-it.litertlm',
    displaySizeGb: '2.5 GB',
    expectedSizeBytes: 2481831936,
    minFreeStorageBytes: 4294967296,
    runtimeLabel: 'litert-lm',
  );
}

/// Manages on-device AI model discovery (`<externalFilesDir>/models/`),
/// manifest lookup, storage preflight, HTTP Range pause/resume downloads,
/// SHA-256 verification, and model loading.
class ModelManagerService extends GetxService {
  ModelManagerService({
    Dio? dio,
    NativeBridgeService? nativeBridge,
    PublicApiService? publicApi,
    this.modelsDirectoryResolver,
    this.modelLoader,
    this.defaultSpec = OnDeviceModelSpec.gemma4E2b,
  })  : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 20),
                receiveTimeout: const Duration(minutes: 10),
                sendTimeout: const Duration(seconds: 20),
              ),
            ),
        _nativeBridgeOverride = nativeBridge,
        _publicApiOverride = publicApi;

  static const String _prefModelPathKey = 'on_device_model_path';
  static const String _prefManifestUrlKey = 'on_device_manifest_url';

  final Dio _dio;
  final NativeBridgeService? _nativeBridgeOverride;
  final PublicApiService? _publicApiOverride;
  final Future<Directory> Function()? modelsDirectoryResolver;
  final Future<bool> Function(String modelPath, String modelName)? modelLoader;
  final OnDeviceModelSpec defaultSpec;

  final RxnString stagedModelPath = RxnString();
  final RxInt stagedModelBytes = 0.obs;
  final RxnInt freeStorageBytes = RxnInt();
  static const String unsupportedDeviceMessage =
      "This phone can't run the on-device AI. TestPilot will use its built-in rules instead.";

  final RxBool isUnsupportedDevice = false.obs;

  /// True in the 32-bit APK, even when it runs on a 64-bit phone.
  @visibleForTesting
  static bool is32BitApp = sizeOf<IntPtr>() == 4;
  final RxBool isChecking = false.obs;
  final RxBool isFetchingManifest = false.obs;
  final RxBool isDownloading = false.obs;
  final RxBool isPaused = false.obs;
  final RxBool isVerifying = false.obs;
  final RxBool isLoadingModel = false.obs;
  final RxBool isModelLoaded = false.obs;
  final RxString activeBackendLabel = 'litert-lm'.obs;
  final RxInt downloadedBytes = 0.obs;
  final RxInt totalBytes = 0.obs;
  final RxDouble downloadProgress = 0.0.obs;
  final Rxn<ManifestModelEntry> remoteManifestModel = Rxn<ManifestModelEntry>();
  final RxnString manifestError = RxnString();
  final RxnString downloadError = RxnString();
  final RxString statusMessage =
      'Checking on-device AI model (rules-only mode ready).'.obs;

  StreamSubscription<NativeEvent>? _nativeEventSub;
  CancelToken? _activeCancelToken;
  bool _usingNativeDownload = false;

  NativeBridgeService? get _nativeBridge {
    if (_nativeBridgeOverride != null) return _nativeBridgeOverride;
    return Get.isRegistered<NativeBridgeService>()
        ? Get.find<NativeBridgeService>()
        : null;
  }

  PublicApiService? get _publicApi {
    if (_publicApiOverride != null) return _publicApiOverride;
    return Get.isRegistered<PublicApiService>()
        ? Get.find<PublicApiService>()
        : null;
  }

  bool get hasStagedModel =>
      stagedModelPath.value != null &&
      stagedModelPath.value!.isNotEmpty &&
      stagedModelBytes.value > 0 &&
      isModelLoaded.value;

  int get requiredFreeStorageBytes =>
      remoteManifestModel.value?.minFreeStorageBytes ??
      defaultSpec.minFreeStorageBytes;

  int get expectedModelSizeBytes {
    final manifestSize = remoteManifestModel.value?.sizeBytes ?? 0;
    return manifestSize > 0
        ? manifestSize
        : defaultSpec.expectedSizeBytes;
  }

  bool get hasEnoughFreeStorage =>
      freeStorageBytes.value == null ||
      freeStorageBytes.value! >= requiredFreeStorageBytes;

  bool get isStorageTooLow =>
      freeStorageBytes.value != null &&
      freeStorageBytes.value! < requiredFreeStorageBytes;

  bool get canResume =>
      !isDownloading.value &&
      !isVerifying.value &&
      !hasStagedModel &&
      isPaused.value &&
      downloadedBytes.value > 0;

  @override
  void onClose() {
    _nativeEventSub?.cancel();
    _activeCancelToken?.cancel('disposed');
    super.onClose();
  }

  /// Resolves `<app external files dir>/models`.
  Future<Directory> resolveModelsDirectory() async {
    if (modelsDirectoryResolver != null) {
      return modelsDirectoryResolver!();
    }

    try {
      final extDir = await getExternalStorageDirectory();
      if (extDir != null) {
        return Directory('${extDir.path}/models');
      }
    } catch (_) {
      // Fall through to native bridge / support directory.
    }

    final bridge = _nativeBridge;
    if (bridge != null) {
      try {
        final info = await bridge.deviceInfo();
        if (info.externalFilesDir.isNotEmpty) {
          return Directory('${info.externalFilesDir}/models');
        }
      } catch (_) {
        // Ignore on host tests where native channel isn't attached.
      }
    }

    final supportDir = await getApplicationSupportDirectory();
    return Directory('${supportDir.path}/models');
  }

  String _targetFileName([ManifestModelEntry? entry]) {
    final url = entry?.url ?? remoteManifestModel.value?.url ?? '';
    final segment = Uri.tryParse(url)?.pathSegments.lastOrNull;
    if (segment != null && segment.trim().isNotEmpty) {
      return segment.trim();
    }
    return defaultSpec.fileName;
  }

  /// Checks `<app external files dir>/models/gemma-4-E2B-it.litertlm` first,
  /// syncs any active native foreground download, and refreshes storage state.
  Future<void> refreshStatus({int? reportedFreeBytes}) async {
    isChecking.value = true;
    try {
      if (reportedFreeBytes != null && reportedFreeBytes >= 0) {
        freeStorageBytes.value = reportedFreeBytes;
      }

      final nativeHandled = await _syncFromNativeDownloadState();
      if (nativeHandled) {
        return;
      }

      final modelsDir = await resolveModelsDirectory();
      final readyFile = await _findReadyExternalModel(modelsDir);
      if (readyFile != null) {
        await _loadVerifiedModel(
          readyFile,
          modelName: remoteManifestModel.value?.name ?? 'Gemma 4 E2B (LiteRT-LM)',
        );
        return;
      }

      // Check if an older manually-imported file was saved in prefs.
      final prefs = await SharedPreferences.getInstance();
      final savedPath = prefs.getString(_prefModelPathKey);
      if (savedPath != null && savedPath.isNotEmpty) {
        final savedFile = File(savedPath);
        if (savedFile.existsSync() && savedFile.lengthSync() > 0) {
          final isDefaultTarget =
              savedFile.uri.pathSegments.last == _targetFileName();
          if (!isDefaultTarget ||
              savedFile.lengthSync() == expectedModelSizeBytes) {
            await _loadVerifiedModel(
              savedFile,
              modelName:
                  remoteManifestModel.value?.name ?? 'Gemma 4 E2B (LiteRT-LM)',
            );
            return;
          }
        }
      }

      // No ready model yet; check for a paused `.part` download to resume.
      stagedModelPath.value = null;
      stagedModelBytes.value = 0;
      isModelLoaded.value = false;
      _syncGlobalAiReady(false);

      final partFile = File('${modelsDir.path}/${_targetFileName()}.part');
      if (partFile.existsSync() && partFile.lengthSync() > 0) {
        final partialLen = partFile.lengthSync();
        final expected = expectedModelSizeBytes;
        downloadedBytes.value = partialLen;
        totalBytes.value = expected;
        downloadProgress.value =
            expected > 0 ? (partialLen / expected).clamp(0.0, 1.0) : 0.0;
        isPaused.value = true;
        statusMessage.value = 'Download paused. Tap Resume to continue.';
        return;
      }

      downloadedBytes.value = 0;
      totalBytes.value = expectedModelSizeBytes;
      downloadProgress.value = 0.0;
      isPaused.value = false;

      if (isStorageTooLow) {
        statusMessage.value = 'Need at least 4 GB free';
      } else if (downloadError.value != null) {
        statusMessage.value = downloadError.value!;
      } else {
        statusMessage.value =
            'No local model staged; rules-only mode is active.';
      }
    } finally {
      isChecking.value = false;
    }
  }

  /// The LiteRT-LM library is 64-bit only. An unknown (empty) ABI list does not block.
  Future<bool> checkDeviceSupport() async {
    var abis = const <String>[];
    try {
      abis = (await _nativeBridge?.deviceInfo())?.supportedAbis ?? abis;
    } catch (_) {
      // Unknown device: do not block.
    }
    isUnsupportedDevice.value = is32BitApp ||
        (abis.isNotEmpty &&
            !abis.contains('arm64-v8a') &&
            !abis.contains('x86_64'));
    return !isUnsupportedDevice.value;
  }

  /// Runs the initial screen setup check (C.5):
  /// 1) Check `<externalFilesDir>/models/gemma-4-E2B-it.litertlm` first.
  /// 2) If not present with matching `sizeBytes`, GET `MODEL_MANIFEST_URL`.
  Future<void> initializeSetup({int? reportedFreeBytes}) async {
    if (!await checkDeviceSupport()) return;
    await refreshStatus(reportedFreeBytes: reportedFreeBytes);
    if (!hasStagedModel && !isDownloading.value && !isVerifying.value) {
      await fetchRemoteManifest();
    }
  }

  Future<File?> _findReadyExternalModel(Directory modelsDir) async {
    final targetName = _targetFileName();
    final primary = File('${modelsDir.path}/$targetName');
    final expected = expectedModelSizeBytes;
    if (primary.existsSync() && expected > 0 && primary.lengthSync() == expected) {
      return primary;
    }
    return null;
  }

  /// Fetches `GET MODEL_MANIFEST_URL` (no login required).
  Future<void> fetchRemoteManifest() async {
    isFetchingManifest.value = true;
    manifestError.value = null;
    try {
      final models = _publicApi != null
          ? await _publicApi!.fetchModelManifest(
              manifestUrl: Env.modelManifestUrl,
            )
          : await _fetchManifestDirect(Env.modelManifestUrl);
      remoteManifestModel.value = models.isNotEmpty ? models.first : null;

      // Re-check local model against manifest sizeBytes in case it differs from fallback.
      final entry = remoteManifestModel.value;
      if (entry != null && !entry.isPlaceholder) {
        final modelsDir = await resolveModelsDirectory();
        final file = File('${modelsDir.path}/${_targetFileName(entry)}');
        if (file.existsSync() &&
            entry.sizeBytes > 0 &&
            file.lengthSync() == entry.sizeBytes) {
          await _loadVerifiedModel(file, modelName: entry.name);
          return;
        }
        if (isStorageTooLow && !hasStagedModel) {
          statusMessage.value = 'Need at least 4 GB free';
        }
      }
    } on ApiError catch (e) {
      manifestError.value = e.isNetwork
          ? 'You appear to be offline. Connect to download the model, or continue in rules-only mode.'
          : e.userFriendlyMessage();
    } catch (_) {
      manifestError.value =
          'Could not load model manifest. Rules-only mode is still available.';
    } finally {
      isFetchingManifest.value = false;
    }
  }

  Future<List<ManifestModelEntry>> _fetchManifestDirect(String url) async {
    try {
      final res = await _dio.get<dynamic>(
        url,
        options: Options(responseType: ResponseType.plain),
      );
      final rawData = res.data;
      final Map<String, dynamic> decoded;
      if (rawData is Map<String, dynamic>) {
        decoded = rawData;
      } else if (rawData is String && rawData.trim().isNotEmpty) {
        decoded = jsonDecode(rawData) as Map<String, dynamic>;
      } else {
        throw const FormatException('Empty manifest payload');
      }
      final list = (decoded['models'] as List<dynamic>?) ?? const <dynamic>[];
      return list
          .map(
            (dynamic e) =>
                ManifestModelEntry.fromJson(e as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    } on FormatException catch (e) {
      throw ApiError(
        null,
        'INVALID_MANIFEST',
        'Invalid model manifest JSON: ${e.message}',
      );
    }
  }

  /// Starts or resumes downloading the manifest model with HTTP Range support,
  /// checks `minFreeStorageBytes`, verifies SHA-256, and loads the model only
  /// after verification succeeds.
  Future<bool> downloadManifestModel() async {
    // Every model download starts here, so this is the one device check.
    if (!await checkDeviceSupport()) {
      downloadError.value = unsupportedDeviceMessage;
      statusMessage.value = unsupportedDeviceMessage;
      return false;
    }
    downloadError.value = null;

    var entry = remoteManifestModel.value;
    if (entry == null) {
      await fetchRemoteManifest();
      entry = remoteManifestModel.value;
    }
    if (entry == null || entry.isPlaceholder) {
      final msg = manifestError.value ??
          'Model manifest is unavailable. Rules-only mode is active.';
      downloadError.value = msg;
      statusMessage.value = msg;
      return false;
    }

    // 2a check: skip download if already at target path with matching sizeBytes.
    final modelsDir = await resolveModelsDirectory();
    final fileName = _targetFileName(entry);
    final destFile = File('${modelsDir.path}/$fileName');
    if (destFile.existsSync() &&
        entry.sizeBytes > 0 &&
        destFile.lengthSync() == entry.sizeBytes) {
      return _loadVerifiedModel(destFile, modelName: entry.name);
    }

    // 2c check: compare free storage with minFreeStorageBytes.
    if (freeStorageBytes.value != null &&
        freeStorageBytes.value! < entry.minFreeStorageBytes) {
      statusMessage.value = 'Need at least 4 GB free';
      downloadError.value = 'Need at least 4 GB free';
      return false;
    }

    modelsDir.createSync(recursive: true);

    // Prefer Android foreground service download so it keeps running if user leaves the app.
    final bridge = _nativeBridge;
    if (bridge != null) {
      try {
        _usingNativeDownload = true;
        isPaused.value = false;
        isDownloading.value = true;
        totalBytes.value = entry.sizeBytes;
        statusMessage.value = 'Downloading ${entry.name}...';
        await bridge.startModelDownload(
          url: entry.url,
          destPath: destFile.path,
          expectedBytes: entry.sizeBytes,
          sha256: entry.sha256,
          modelName: entry.name,
        );
        _ensureNativeEventListener();
        return true;
      } on NativeBridgeException catch (e) {
        _usingNativeDownload = false;
        if (!e.isNotImplemented) {
          isDownloading.value = false;
          downloadError.value = e.message;
          statusMessage.value = 'Download failed: ${e.message}';
          return false;
        }
        // Native method not attached (e.g. host tests): fall back to Dart Range download.
      }
    }

    return _downloadWithDartRange(entry, modelsDir, fileName);
  }

  Future<bool> _downloadWithDartRange(
    ManifestModelEntry entry,
    Directory modelsDir,
    String fileName,
  ) async {
    final partFile = File('${modelsDir.path}/$fileName.part');
    final destFile = File('${modelsDir.path}/$fileName');

    isDownloading.value = true;
    isPaused.value = false;
    isVerifying.value = false;
    downloadError.value = null;

    try {
      var existingBytes = partFile.existsSync() ? partFile.lengthSync() : 0;
      if (entry.sizeBytes > 0 && existingBytes > entry.sizeBytes) {
        await partFile.delete();
        existingBytes = 0;
      }

      if (!(entry.sizeBytes > 0 && existingBytes == entry.sizeBytes)) {
        var attemptFromZero = false;
        while (true) {
          final rangeStart = attemptFromZero ? 0 : existingBytes;
          final cancelToken = CancelToken();
          _activeCancelToken = cancelToken;

          Response<ResponseBody> response;
          try {
            response = await _dio.get<ResponseBody>(
              entry.url,
              cancelToken: cancelToken,
              options: Options(
                responseType: ResponseType.stream,
                headers: rangeStart > 0
                    ? <String, dynamic>{'Range': 'bytes=$rangeStart-'}
                    : null,
                validateStatus: (int? s) =>
                    s != null && (s == 200 || s == 206 || s == 416),
              ),
            );
          } on DioException catch (e) {
            if (CancelToken.isCancel(e)) {
              isDownloading.value = false;
              isPaused.value = true;
              statusMessage.value = 'Download paused. Tap Resume to continue.';
              return false;
            }
            rethrow;
          }

          final code = response.statusCode ?? 200;
          if (code == 416) {
            if (entry.sizeBytes > 0 && existingBytes == entry.sizeBytes) {
              break;
            }
            if (!attemptFromZero && existingBytes > 0) {
              if (partFile.existsSync()) await partFile.delete();
              existingBytes = 0;
              attemptFromZero = true;
              continue;
            }
            throw ApiError(
              416,
              'RANGE_NOT_SATISFIABLE',
              'Server rejected resume range.',
            );
          }

          final append = code == 206 && rangeStart > 0;
          final contentRange = response.headers.value('content-range');
          final contentLength =
              int.tryParse(response.headers.value('content-length') ?? '') ?? 0;
          final resolvedTotal = _resolveTotalBytes(
            code: code,
            contentRange: contentRange,
            contentLength: contentLength,
            rangeStart: append ? rangeStart : 0,
            expectedBytes: entry.sizeBytes,
          );
          totalBytes.value = resolvedTotal;

          var received = append ? rangeStart : 0;
          downloadedBytes.value = received;
          if (resolvedTotal > 0) {
            downloadProgress.value = (received / resolvedTotal).clamp(0.0, 1.0);
          }

          final sink = partFile.openWrite(
            mode: append ? FileMode.append : FileMode.write,
          );
          var cancelled = false;
          try {
            final stream = response.data?.stream;
            if (stream != null) {
              await for (final chunk in stream) {
                sink.add(chunk);
                received += chunk.length;
                downloadedBytes.value = received;
                if (resolvedTotal > 0) {
                  downloadProgress.value =
                      (received / resolvedTotal).clamp(0.0, 1.0);
                }
              }
            }
          } on DioException catch (e) {
            if (CancelToken.isCancel(e)) {
              cancelled = true;
            } else {
              rethrow;
            }
          } finally {
            await sink.flush();
            await sink.close();
            _activeCancelToken = null;
          }

          if (cancelled || cancelToken.isCancelled) {
            isDownloading.value = false;
            isPaused.value = true;
            statusMessage.value = 'Download paused. Tap Resume to continue.';
            return false;
          }
          break;
        }
      }

      isDownloading.value = false;

      if (entry.sizeBytes > 0 && partFile.lengthSync() < entry.sizeBytes) {
        downloadError.value =
            'Download ended early (${partFile.lengthSync()} / ${entry.sizeBytes} bytes). Tap Resume to continue.';
        isPaused.value = true;
        statusMessage.value = downloadError.value!;
        return false;
      }

      // 2e: Compute SHA-256 and compare with manifest sha256 before loading.
      isVerifying.value = true;
      statusMessage.value = 'Verifying SHA-256 checksum...';

      final digest = await sha256.bind(partFile.openRead()).first;
      final actualHash = digest.toString().toLowerCase();
      final expectedHash = entry.sha256.trim().toLowerCase();

      if (expectedHash.isNotEmpty && actualHash != expectedHash) {
        if (partFile.existsSync()) await partFile.delete();
        if (destFile.existsSync()) await destFile.delete();
        isVerifying.value = false;
        isPaused.value = false;
        isModelLoaded.value = false;
        stagedModelPath.value = null;
        stagedModelBytes.value = 0;
        downloadedBytes.value = 0;
        downloadProgress.value = 0.0;
        _syncGlobalAiReady(false);
        downloadError.value =
            'SHA-256 checksum mismatch. The downloaded file was deleted.';
        statusMessage.value = downloadError.value!;
        return false;
      }

      if (destFile.existsSync()) await destFile.delete();
      await partFile.rename(destFile.path);
      isVerifying.value = false;
      isPaused.value = false;

      // 2f: Only after verification passes, load the model.
      return await _loadVerifiedModel(destFile, modelName: entry.name);
    } on DioException catch (e) {
      isDownloading.value = false;
      isVerifying.value = false;
      final isOfflineErr = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.error is SocketException;
      final msg = isOfflineErr
          ? 'You appear to be offline. Check your connection and tap Retry (rules-only mode still works).'
          : ApiError.fromDio(e).userFriendlyMessage();
      downloadError.value = msg;
      isPaused.value = partFile.existsSync() && partFile.lengthSync() > 0;
      statusMessage.value = msg;
      return false;
    } catch (e) {
      isDownloading.value = false;
      isVerifying.value = false;
      downloadError.value = 'Model download failed: $e';
      isPaused.value = partFile.existsSync() && partFile.lengthSync() > 0;
      statusMessage.value = downloadError.value!;
      return false;
    } finally {
      _activeCancelToken = null;
      isDownloading.value = false;
      isVerifying.value = false;
    }
  }

  int _resolveTotalBytes({
    required int code,
    required String? contentRange,
    required int contentLength,
    required int rangeStart,
    required int expectedBytes,
  }) {
    if (code == 206 && contentRange != null && contentRange.contains('/')) {
      final parsed = int.tryParse(contentRange.split('/').last.trim());
      if (parsed != null && parsed > 0) return parsed;
    }
    if (contentLength > 0) {
      return code == 206 ? rangeStart + contentLength : contentLength;
    }
    return expectedBytes;
  }

  /// Pauses an active download while preserving the `.part` file for HTTP Range resume.
  Future<void> pauseDownload() async {
    if (!isDownloading.value) return;
    if (_usingNativeDownload && _nativeBridge != null) {
      try {
        await _nativeBridge!.pauseModelDownload();
      } on NativeBridgeException {
        // Ignore if native channel is unavailable.
      }
    }
    _activeCancelToken?.cancel('paused');
    isDownloading.value = false;
    isPaused.value = true;
    statusMessage.value = 'Download paused. Tap Resume to continue.';
  }

  /// Retries manifest fetch (if missing) and model download after an error.
  Future<bool> retryDownload() async {
    downloadError.value = null;
    manifestError.value = null;
    if (remoteManifestModel.value == null) {
      await fetchRemoteManifest();
    }
    return downloadManifestModel();
  }

  /// Loads a verified model file into the on-device runtime.
  Future<bool> _loadVerifiedModel(
    File modelFile, {
    required String modelName,
  }) async {
    if (!modelFile.existsSync() || modelFile.lengthSync() <= 0) {
      isModelLoaded.value = false;
      stagedModelPath.value = null;
      stagedModelBytes.value = 0;
      _syncGlobalAiReady(false);
      downloadError.value = 'Model file missing on disk.';
      statusMessage.value = downloadError.value!;
      return false;
    }

    isLoadingModel.value = true;
    statusMessage.value = 'Loading $modelName...';
    try {
      bool loaded;
      if (modelLoader != null) {
        loaded = await modelLoader!(modelFile.path, modelName);
      } else {
        final bridge = _nativeBridge;
        if (bridge != null) {
          try {
            final res = await bridge.loadLocalModel(modelFile.path);
            loaded = res['loaded'] == true;
            final backend = res['backend']?.toString();
            if (backend != null && backend.isNotEmpty) {
              activeBackendLabel.value = backend;
            }
          } on NativeBridgeException catch (e) {
            if (!e.isNotImplemented) {
              isModelLoaded.value = false;
              _syncGlobalAiReady(false);
              downloadError.value = 'Failed to initialize on-device model: ${e.message}';
              statusMessage.value = downloadError.value!;
              return false;
            }
            loaded = await _verifyDartCompositeService(modelFile);
          }
        } else {
          loaded = await _verifyDartCompositeService(modelFile);
        }
      }

      if (!loaded) {
        isModelLoaded.value = false;
        _syncGlobalAiReady(false);
        downloadError.value = 'Model verification passed, but loading failed.';
        statusMessage.value = downloadError.value!;
        return false;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefModelPathKey, modelFile.path);
      final url = remoteManifestModel.value?.url;
      if (url != null && url.isNotEmpty) {
        await prefs.setString(_prefManifestUrlKey, url);
      }

      final size = modelFile.lengthSync();
      stagedModelPath.value = modelFile.path;
      stagedModelBytes.value = size;
      downloadedBytes.value = size;
      totalBytes.value = size;
      downloadProgress.value = 1.0;
      isPaused.value = false;
      isModelLoaded.value = true;
      downloadError.value = null;
      statusMessage.value = 'Model ready';
      _syncGlobalAiReady(true);
      return true;
    } catch (e) {
      isModelLoaded.value = false;
      _syncGlobalAiReady(false);
      downloadError.value = 'Failed to load model: $e';
      statusMessage.value = downloadError.value!;
      return false;
    } finally {
      isLoadingModel.value = false;
    }
  }

  Future<bool> _verifyDartCompositeService(File modelFile) async {
    final service = CompositeAiService(
      localModelPath: modelFile.path,
      localModelName: modelFile.uri.pathSegments.last,
    );
    await service.load();
    final health = await service.healthCheck();
    await service.dispose();
    return health.isReady;
  }

  void _ensureNativeEventListener() {
    if (_nativeEventSub != null) return;
    final bridge = _nativeBridge;
    if (bridge == null) return;
    try {
      _nativeEventSub = bridge.nativeEvents.listen(
        (NativeEvent event) {
          if (event.type == 'model_download_status') {
            unawaited(_applyNativeStatusPayload(event.payload));
          }
        },
        onError: (_) {
          // Ignore on host tests where EventChannel is unattached.
        },
      );
    } on MissingPluginException {
      // Ignore in host tests.
    } catch (_) {
      // Ignore in host tests.
    }
  }

  Future<bool> _syncFromNativeDownloadState() async {
    final bridge = _nativeBridge;
    if (bridge == null) return false;
    try {
      final status = await bridge.getModelDownloadStatus();
      _ensureNativeEventListener();
      final state = status['state']?.toString() ?? 'idle';
      if (state == 'idle') return false;
      return await _applyNativeStatusPayload(status);
    } on NativeBridgeException {
      return false;
    }
  }

  Future<bool> _applyNativeStatusPayload(Map<String, Object?> payload) async {
    final state = payload['state']?.toString() ?? 'idle';
    final dlBytes = (payload['downloadedBytes'] as num?)?.toInt() ?? 0;
    final totBytes = (payload['totalBytes'] as num?)?.toInt() ?? expectedModelSizeBytes;
    final destPath = payload['destPath']?.toString() ?? '';
    final message = payload['message']?.toString();

    downloadedBytes.value = dlBytes;
    totalBytes.value = totBytes;
    if (totBytes > 0) {
      downloadProgress.value = (dlBytes / totBytes).clamp(0.0, 1.0);
    }

    switch (state) {
      case 'downloading':
        _usingNativeDownload = true;
        isDownloading.value = true;
        isPaused.value = false;
        isVerifying.value = false;
        downloadError.value = null;
        statusMessage.value = message ?? 'Downloading model...';
        return true;
      case 'verifying':
        _usingNativeDownload = true;
        isDownloading.value = false;
        isPaused.value = false;
        isVerifying.value = true;
        downloadError.value = null;
        statusMessage.value = message ?? 'Verifying SHA-256 checksum...';
        return true;
      case 'paused':
        _usingNativeDownload = false;
        isDownloading.value = false;
        isPaused.value = true;
        isVerifying.value = false;
        statusMessage.value = message ?? 'Download paused. Tap Resume to continue.';
        return true;
      case 'completed':
        _usingNativeDownload = false;
        isDownloading.value = false;
        isPaused.value = false;
        isVerifying.value = false;
        if (destPath.isNotEmpty) {
          final file = File(destPath);
          if (file.existsSync()) {
            if (!isModelLoaded.value && !isLoadingModel.value) {
              await _loadVerifiedModel(
                file,
                modelName:
                    remoteManifestModel.value?.name ?? 'Gemma 4 E2B (LiteRT-LM)',
              );
            }
            return true;
          }
        }
        return false;
      case 'error':
        _usingNativeDownload = false;
        isDownloading.value = false;
        isVerifying.value = false;
        isModelLoaded.value = false;
        stagedModelPath.value = null;
        stagedModelBytes.value = 0;
        _syncGlobalAiReady(false);
        downloadError.value = message ?? 'Model download failed.';
        statusMessage.value = downloadError.value!;
        isPaused.value = dlBytes > 0;
        return false;
      default:
        return false;
    }
  }

  /// Lets the developer select a pre-downloaded `.litertlm` / `.gguf` / `.bin` model file.
  Future<bool> importLocalModelFile() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    final path = files.isNotEmpty ? files.first.path : null;
    if (path == null || path.isEmpty) return false;

    final lower = path.toLowerCase();
    if (!lower.endsWith('.litertlm') &&
        !lower.endsWith('.gguf') &&
        !lower.endsWith('.bin') &&
        !lower.endsWith('.task')) {
      statusMessage.value =
          'Unsupported model format. Expected .litertlm, .gguf, .bin, or .task.';
      return false;
    }

    final src = File(path);
    if (!src.existsSync() || src.lengthSync() == 0) {
      statusMessage.value = 'Selected model file is missing or empty.';
      return false;
    }

    final modelsDir = await resolveModelsDirectory();
    modelsDir.createSync(recursive: true);
    final destName = path.split(RegExp(r'[/\\]')).last;
    final dest = File('${modelsDir.path}/$destName');

    if (src.absolute.path != dest.absolute.path) {
      await src.copy(dest.path);
    }

    return _loadVerifiedModel(dest, modelName: destName);
  }

  Future<void> clearStagedModel() async {
    if (_nativeBridge != null) {
      try {
        await _nativeBridge!.unloadLocalModel();
      } on NativeBridgeException {
        // Ignore on host tests.
      }
    }
    if (_usingNativeDownload && _nativeBridge != null) {
      try {
        await _nativeBridge!.cancelModelDownload();
      } on NativeBridgeException {
        // Ignore on host tests.
      }
    }
    _activeCancelToken?.cancel('cleared');
    _usingNativeDownload = false;

    final current = stagedModelPath.value;
    if (current != null && current.isNotEmpty) {
      final f = File(current);
      if (f.existsSync()) {
        await f.delete();
      }
    }
    final modelsDir = await resolveModelsDirectory();
    final partFile = File('${modelsDir.path}/${_targetFileName()}.part');
    if (partFile.existsSync()) {
      await partFile.delete();
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefModelPathKey);
    await prefs.remove(_prefManifestUrlKey);
    stagedModelPath.value = null;
    stagedModelBytes.value = 0;
    downloadedBytes.value = 0;
    downloadProgress.value = 0.0;
    isPaused.value = false;
    isDownloading.value = false;
    isVerifying.value = false;
    isModelLoaded.value = false;
    downloadError.value = null;
    _syncGlobalAiReady(false);
    statusMessage.value = 'Cleared local model; rules-only mode is active.';
  }

  void _syncGlobalAiReady(bool ready) {
    if (Get.isRegistered<TestPilotStateService>()) {
      Get.find<TestPilotStateService>().aiModelReady.value = ready;
    }
  }
}
