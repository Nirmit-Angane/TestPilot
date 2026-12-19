import 'package:get/get.dart';

import '../../core/services/native_bridge_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/services/testpilot_state_service.dart';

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

    if (!Get.isRegistered<TestPilotStateService>()) {
      Get.put<TestPilotStateService>(
        TestPilotStateService(
          nativeBridge: nativeBridge,
          storageService: storageService,
        ),
        permanent: true,
      );
    }
  }
}
