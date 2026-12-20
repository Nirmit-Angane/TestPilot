import 'dart:async';

import 'package:get/get.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/deep_link_service.dart';
import '../../core/services/native_bridge_service.dart';
import '../../core/services/public_api_service.dart';
import '../../core/services/settings_sync_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../features/ai_setup/services/model_manager_service.dart';

/// Registers application-wide services with GetX dependency injection.
class InitialBinding extends Bindings {
  @override
  void dependencies() {
    final nativeBridge = Get.isRegistered<NativeBridgeService>()
        ? Get.find<NativeBridgeService>()
        : Get.put<NativeBridgeService>(NativeBridgeService(), permanent: true);

    final storageService = Get.isRegistered<StorageService>()
        ? Get.find<StorageService>()
        : Get.put<StorageService>(StorageService(), permanent: true);

    final stateService = Get.isRegistered<TestPilotStateService>()
        ? Get.find<TestPilotStateService>()
        : Get.put<TestPilotStateService>(
            TestPilotStateService(
              nativeBridge: nativeBridge,
              storageService: storageService,
            ),
            permanent: true,
          );

    final authService = Get.isRegistered<AuthService>()
        ? Get.find<AuthService>()
        : Get.put<AuthService>(
            AuthService(storageService: storageService),
            permanent: true,
          );

    if (!Get.isRegistered<PublicApiService>()) {
      Get.put<PublicApiService>(PublicApiService(), permanent: true);
    }

    if (!Get.isRegistered<SettingsSyncService>()) {
      Get.put<SettingsSyncService>(
        SettingsSyncService(
          authService: authService,
          stateService: stateService,
          storageService: storageService,
        ),
        permanent: true,
      );
    }

    if (!Get.isRegistered<ModelManagerService>()) {
      final modelManager = Get.put<ModelManagerService>(
        ModelManagerService(),
        permanent: true,
      );
      unawaited(modelManager.refreshStatus());
    }

    final deepLinkService = Get.isRegistered<DeepLinkService>()
        ? Get.find<DeepLinkService>()
        : Get.put<DeepLinkService>(
            DeepLinkService(authService: authService),
            permanent: true,
          );
    unawaited(deepLinkService.init());
  }
}
