import 'dart:io';

import 'package:get/get.dart';

import '../../../core/models/qa_models.dart';
import '../../../core/services/native_bridge_service.dart';
import '../services/apk_service.dart';

/// Manages APK selection, validation, native inspection, and install prompts.
class ApkManagerController extends GetxController {
  ApkManagerController({required this.apkService});

  final ApkService apkService;

  final RxBool isLoading = false.obs;
  final Rxn<ApkMetadata> selectedApk = Rxn<ApkMetadata>();
  final RxnString errorMessage = RxnString();
  final RxnString nativeWarning = RxnString();

  /// Opens the system file picker and inspects the chosen `.apk`.
  Future<bool> importApk() async {
    errorMessage.value = null;
    nativeWarning.value = null;
    try {
      final path = await apkService.pickApkFile();
      if (path == null) return false;
      return await inspectApkPath(path);
    } on Exception catch (e) {
      errorMessage.value = 'Could not open APK picker: $e';
      return false;
    }
  }

  /// Validates and inspects a known local [filePath].
  Future<bool> inspectApkPath(String filePath) async {
    isLoading.value = true;
    errorMessage.value = null;
    nativeWarning.value = null;
    try {
      final result = await apkService.inspectApk(filePath);
      selectedApk.value = result.metadata;
      nativeWarning.value = result.nativeWarning;
      return true;
    } on FileSystemException catch (e) {
      selectedApk.value = null;
      errorMessage.value = e.message;
      return false;
    } on Exception catch (e) {
      selectedApk.value = null;
      errorMessage.value = e.toString();
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Launches Android's user-approved installation dialog for the selected APK.
  Future<void> installSelectedApk() async {
    final apk = selectedApk.value;
    if (apk == null) return;
    try {
      await apkService.requestInstall(apk.filePath);
    } on NativeBridgeException catch (e) {
      errorMessage.value = e.message;
    }
  }
}
