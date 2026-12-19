import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';

import '../../../core/models/qa_models.dart';
import '../../../core/services/storage_service.dart';

/// Validated QA test configuration state for Module B.
class TestConfigurationController extends GetxController {
  TestConfigurationController({required StorageService storageService})
      : _secureStorage = storageService.secureStorage;

  final FlutterSecureStorage _secureStorage;

  final RxString objective = ''.obs;
  final Rx<TestDepth> depth = TestDepth.quick.obs;
  final RxSet<TestCategory> selectedCategories = <TestCategory>{
    TestCategory.functional,
    TestCategory.ui,
    TestCategory.navigation,
    TestCategory.inputValidation,
    TestCategory.errorDetection,
  }.obs;
  final RxString testUsername = ''.obs;
  final RxString testPassword = ''.obs;
  final RxString additionalInstructions = ''.obs;
  final RxBool authorizedAppConfirmed = false.obs;
  final RxnString validationError = RxnString();

  static const String _secureUsernameKey = 'testpilot_cfg_test_username';
  static const String _securePasswordKey = 'testpilot_cfg_test_password';

  void toggleCategory(TestCategory category) {
    if (selectedCategories.contains(category)) {
      selectedCategories.remove(category);
    } else {
      selectedCategories.add(category);
    }
  }

  /// Validates configuration and safety constraints before planning/execution.
  bool validateConfiguration() {
    if (objective.value.trim().length < 5) {
      validationError.value =
          'Enter a clear testing objective (at least 5 characters).';
      return false;
    }
    if (selectedCategories.isEmpty) {
      validationError.value = 'Select at least one test category.';
      return false;
    }
    if (!authorizedAppConfirmed.value) {
      validationError.value =
          'Confirm you own or are authorized to test this application.';
      return false;
    }
    validationError.value = null;
    return true;
  }

  /// Persists optional credentials strictly inside Android Keystore.
  Future<void> saveCredentialsSecurely() async {
    if (testUsername.value.trim().isEmpty && testPassword.value.isEmpty) {
      return;
    }
    await _secureStorage.write(
      key: _secureUsernameKey,
      value: testUsername.value.trim(),
    );
    await _secureStorage.write(
      key: _securePasswordKey,
      value: testPassword.value,
    );
  }
}
