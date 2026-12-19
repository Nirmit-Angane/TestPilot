import 'dart:io';

import 'package:file_picker/file_picker.dart';

import '../../../core/models/qa_models.dart';
import '../../../core/services/native_bridge_service.dart';

/// Result of validating a local `.apk` file before inspection.
class ApkValidationResult {
  const ApkValidationResult({
    required this.isValid,
    required this.filePath,
    required this.fileSizeBytes,
    this.errorMessage,
  });

  final bool isValid;
  final String filePath;
  final int fileSizeBytes;
  final String? errorMessage;
}

/// Result of inspecting an APK via filesystem checks and the native bridge.
class ApkInspectionResult {
  const ApkInspectionResult({
    required this.metadata,
    this.nativeWarning,
  });

  final ApkMetadata metadata;
  final String? nativeWarning;
}

/// Handles `.apk` file selection, local file validation, native metadata
/// inspection, and user-approved Android installation requests.
class ApkService {
  ApkService({required this.nativeBridge});

  final NativeBridgeService nativeBridge;

  /// Opens Android's system file picker filtered to `.apk` files.
  Future<String?> pickApkFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['apk'],
    );
    return files.isEmpty ? null : files.first.path;
  }

  /// Validates that [filePath] points to a readable, non-empty `.apk` file.
  Future<ApkValidationResult> validateApkFile(String filePath) async {
    final trimmed = filePath.trim();
    if (trimmed.isEmpty) {
      return const ApkValidationResult(
        isValid: false,
        filePath: '',
        fileSizeBytes: 0,
        errorMessage: 'No APK file path provided.',
      );
    }
    if (!trimmed.toLowerCase().endsWith('.apk')) {
      return ApkValidationResult(
        isValid: false,
        filePath: trimmed,
        fileSizeBytes: 0,
        errorMessage: 'Selected file is not an .apk package.',
      );
    }

    final file = File(trimmed);
    if (!await file.exists()) {
      return ApkValidationResult(
        isValid: false,
        filePath: trimmed,
        fileSizeBytes: 0,
        errorMessage: 'Selected APK file does not exist.',
      );
    }

    try {
      final stat = await file.stat();
      if (stat.size <= 0) {
        return ApkValidationResult(
          isValid: false,
          filePath: trimmed,
          fileSizeBytes: 0,
          errorMessage: 'Selected APK file is empty (0 bytes).',
        );
      }
      final handle = await file.open(mode: FileMode.read);
      await handle.close();

      return ApkValidationResult(
        isValid: true,
        filePath: trimmed,
        fileSizeBytes: stat.size,
      );
    } on FileSystemException catch (e) {
      return ApkValidationResult(
        isValid: false,
        filePath: trimmed,
        fileSizeBytes: 0,
        errorMessage: 'APK file is not readable: ${e.message}',
      );
    }
  }

  /// Validates [filePath] and requests native Android `PackageManager` metadata.
  Future<ApkInspectionResult> inspectApk(String filePath) async {
    final validation = await validateApkFile(filePath);
    if (!validation.isValid) {
      throw FileSystemException(
        validation.errorMessage ?? 'Invalid APK file.',
        filePath,
      );
    }

    try {
      final nativeMeta = await nativeBridge.inspectApk(validation.filePath);
      return ApkInspectionResult(
        metadata: ApkMetadata(
          filePath: validation.filePath,
          fileSizeBytes: nativeMeta.fileSizeBytes > 0
              ? nativeMeta.fileSizeBytes
              : validation.fileSizeBytes,
          appName: nativeMeta.appName,
          packageName: nativeMeta.packageName,
          versionName: nativeMeta.versionName,
          versionCode: nativeMeta.versionCode,
          minSdk: nativeMeta.minSdk,
          isInstalled: nativeMeta.isInstalled,
          iconBase64: nativeMeta.iconBase64,
          metadataResolvedNatively: true,
        ),
      );
    } on NativeBridgeException catch (e) {
      final fileName =
          validation.filePath.split(Platform.pathSeparator).last;
      return ApkInspectionResult(
        metadata: ApkMetadata(
          filePath: validation.filePath,
          fileSizeBytes: validation.fileSizeBytes,
          appName: fileName.replaceAll(
            RegExp(r'\.apk$', caseSensitive: false),
            '',
          ),
          packageName: 'Unavailable (native inspectApk pending)',
          versionName: 'Unknown',
          versionCode: 0,
          minSdk: 0,
          isInstalled: false,
          metadataResolvedNatively: false,
        ),
        nativeWarning: e.message,
      );
    }
  }

  /// Requests Android's user-approved package installation flow for [filePath].
  Future<void> requestInstall(String filePath) async {
    await nativeBridge.installApk(filePath);
  }
}
