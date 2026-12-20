import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/models/backend_models.dart';
import '../../../core/network/api_error.dart';
import '../../../core/services/public_api_service.dart';

/// Descriptor for an on-device LiteRT-LM / GGUF model candidate (Phase G2).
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

  /// Gemma 4 E2B (~2.58 GB, requires >= 4 GB free storage per Design §0 #1 / §2.4).
  static const OnDeviceModelSpec gemma4E2b = OnDeviceModelSpec(
    id: 'gemma-4-e2b-it',
    fileName: 'gemma-4-e2b-it.litertlm',
    displaySizeGb: '2.58 GB',
    expectedSizeBytes: 2770253906,
    minFreeStorageBytes: 4294967296,
    runtimeLabel: 'GPU / CPU fallback',
  );
}

/// Manages local on-device AI model files, remote manifest lookup, storage
/// preflight, and SHA-256 verification (§14).
class ModelManagerService extends GetxService {
  static const String _prefModelPathKey = 'on_device_model_path';
  static const String _prefManifestUrlKey = 'on_device_manifest_url';

  final RxnString stagedModelPath = RxnString();
  final RxInt stagedModelBytes = 0.obs;
  final RxInt freeStorageBytes = 0.obs;
  final RxBool isChecking = false.obs;
  final RxBool isFetchingManifest = false.obs;
  final RxBool isDownloading = false.obs;
  final RxDouble downloadProgress = 0.0.obs;
  final Rxn<ManifestModelEntry> remoteManifestModel = Rxn<ManifestModelEntry>();
  final RxnString manifestError = RxnString();
  final RxString statusMessage =
      'No local model staged (rules-only offline mode ready).'.obs;

  bool get hasStagedModel =>
      stagedModelPath.value != null &&
      stagedModelPath.value!.isNotEmpty &&
      stagedModelBytes.value > 0;

  bool get hasEnoughFreeStorage {
    final requiredBytes = remoteManifestModel.value?.minFreeStorageBytes ??
        OnDeviceModelSpec.gemma4E2b.minFreeStorageBytes;
    return freeStorageBytes.value == 0 ||
        freeStorageBytes.value >= requiredBytes;
  }

  Future<void> refreshStatus({int? reportedFreeBytes}) async {
    isChecking.value = true;
    try {
      if (reportedFreeBytes != null && reportedFreeBytes > 0) {
        freeStorageBytes.value = reportedFreeBytes;
      }
      final prefs = await SharedPreferences.getInstance();
      final savedPath = prefs.getString(_prefModelPathKey);
      if (savedPath != null && savedPath.isNotEmpty) {
        final file = File(savedPath);
        if (file.existsSync() && file.lengthSync() > 0) {
          stagedModelPath.value = file.absolute.path;
          stagedModelBytes.value = file.lengthSync();
          statusMessage.value =
              'Local model staged (${(stagedModelBytes.value / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB).';
          return;
        }
      }
      stagedModelPath.value = null;
      stagedModelBytes.value = 0;
      statusMessage.value =
          'No local model staged; rules-only offline mode is active.';
    } finally {
      isChecking.value = false;
    }
  }

  /// Fetches `GET /v1/model/manifest` (no login required, §14).
  Future<void> fetchRemoteManifest() async {
    if (!Get.isRegistered<PublicApiService>()) return;
    isFetchingManifest.value = true;
    manifestError.value = null;
    try {
      final models = await Get.find<PublicApiService>().fetchModelManifest();
      remoteManifestModel.value = models.isNotEmpty ? models.first : null;
    } on ApiError catch (e) {
      manifestError.value = e.userFriendlyMessage();
    } catch (_) {
      manifestError.value = 'Could not load model manifest.';
    } finally {
      isFetchingManifest.value = false;
    }
  }

  /// Downloads the remote manifest model and verifies its SHA-256 checksum.
  Future<bool> downloadManifestModel() async {
    final entry = remoteManifestModel.value;
    if (entry == null || entry.isPlaceholder) {
      statusMessage.value =
          'Remote model manifest is a placeholder. Stage a local file instead.';
      return false;
    }
    if (!hasEnoughFreeStorage) {
      statusMessage.value = 'Not enough free storage for ${entry.name}.';
      return false;
    }

    isDownloading.value = true;
    downloadProgress.value = 0.0;
    try {
      final supportDir = await getApplicationSupportDirectory();
      final modelDir = Directory('${supportDir.path}/models')
        ..createSync(recursive: true);
      final fileName = Uri.tryParse(entry.url)?.pathSegments.lastOrNull ??
          '${entry.id}-${entry.version}.bin';
      final tempFile = File('${modelDir.path}/$fileName.part');
      final destFile = File('${modelDir.path}/$fileName');

      await Dio().download(
        entry.url,
        tempFile.path,
        onReceiveProgress: (int received, int total) {
          final denom = total > 0 ? total : entry.sizeBytes;
          if (denom > 0) {
            downloadProgress.value = (received / denom).clamp(0.0, 1.0);
          }
        },
      );

      final digest = await sha256.bind(tempFile.openRead()).first;
      if (digest.toString().toLowerCase() != entry.sha256.trim().toLowerCase()) {
        if (tempFile.existsSync()) await tempFile.delete();
        statusMessage.value =
            'Downloaded file checksum mismatch. Please retry.';
        return false;
      }

      if (destFile.existsSync()) await destFile.delete();
      await tempFile.rename(destFile.path);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefModelPathKey, destFile.path);
      await prefs.setString(_prefManifestUrlKey, entry.url);

      stagedModelPath.value = destFile.path;
      stagedModelBytes.value = destFile.lengthSync();
      statusMessage.value = 'Downloaded and verified ${entry.name}.';
      return true;
    } catch (e) {
      statusMessage.value = 'Model download failed: $e';
      return false;
    } finally {
      isDownloading.value = false;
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

    final supportDir = await getApplicationSupportDirectory();
    final modelDir = Directory('${supportDir.path}/models')
      ..createSync(recursive: true);
    final destName = path.split(RegExp(r'[/\\]')).last;
    final dest = File('${modelDir.path}/$destName');

    if (src.absolute.path != dest.absolute.path) {
      await src.copy(dest.path);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefModelPathKey, dest.path);
    stagedModelPath.value = dest.path;
    stagedModelBytes.value = dest.lengthSync();
    statusMessage.value =
        'Staged $destName (${(stagedModelBytes.value / (1024 * 1024)).toStringAsFixed(1)} MB).';
    return true;
  }

  Future<void> clearStagedModel() async {
    final current = stagedModelPath.value;
    if (current != null && current.isNotEmpty) {
      final f = File(current);
      if (f.existsSync()) {
        await f.delete();
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefModelPathKey);
    await prefs.remove(_prefManifestUrlKey);
    stagedModelPath.value = null;
    stagedModelBytes.value = 0;
    statusMessage.value = 'Cleared staged local model.';
  }
}
