import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/backend_models.dart';
import '../network/api_error.dart';
import 'auth_service.dart';
import 'storage_service.dart';
import 'testpilot_state_service.dart';

/// Offline-first settings sync backed by `GET /v1/me/settings` and
/// `PUT /v1/me/settings` with optimistic concurrency (§7).
class SettingsSyncService extends GetxService {
  SettingsSyncService({
    required this.authService,
    required this.stateService,
    this.storageService,
  });

  static const String _prefVersionKey = 'settings_sync_version_v1';
  static const String _prefDocKey = 'settings_sync_doc_v1';

  final AuthService authService;
  final TestPilotStateService stateService;
  final StorageService? storageService;

  final RxInt serverVersion = 1.obs;
  final RxBool isSyncing = false.obs;
  final RxnString lastSyncError = RxnString();

  Timer? _debounceTimer;
  bool _applyingRemote = false;

  Future<SharedPreferences?> _prefs() async {
    if (storageService?.preferences != null) {
      return storageService!.preferences;
    }
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  @override
  void onInit() {
    super.onInit();
    _loadLocalSettings();
    _attachReactiveListeners();
    authService.onSessionEstablished = () {
      unawaited(pullSettings());
    };
  }

  @override
  void onClose() {
    _debounceTimer?.cancel();
    super.onClose();
  }

  void _attachReactiveListeners() {
    ever<int>(stateService.stepBudget, (_) => _onLocalSettingChanged());
    ever<bool>(stateService.tryTrickyInputs, (_) => _onLocalSettingChanged());
    ever<bool>(stateService.rotationTest, (_) => _onLocalSettingChanged());
    ever<List<String>>(
      stateService.neverTapWords,
      (_) => _onLocalSettingChanged(),
    );
    ever<bool>(
      stateService.visionChecksEnabled,
      (_) => _onLocalSettingChanged(),
    );
    ever<int>(
      stateService.deleteTestsOlderThanDays,
      (_) => _onLocalSettingChanged(),
    );
    ever<List<String>>(
      stateService.dismissedTips,
      (_) => _onLocalSettingChanged(),
    );
  }

  void _onLocalSettingChanged() {
    if (_applyingRemote) return;
    unawaited(_saveLocalDoc(currentLocalDoc()));
    if (authService.isLoggedIn) {
      schedulePush();
    }
  }

  Future<void> _loadLocalSettings() async {
    final prefs = await _prefs();
    if (prefs == null) return;
    serverVersion.value = prefs.getInt(_prefVersionKey) ?? 1;
    final raw = prefs.getString(_prefDocKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final doc = SettingsDoc.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      _applyToState(doc);
    } catch (_) {
      // Keep defaults on parse failure.
    }
  }

  Future<void> _saveLocalDoc(SettingsDoc doc, {int? version}) async {
    final prefs = await _prefs();
    if (prefs == null) return;
    await prefs.setString(_prefDocKey, jsonEncode(doc.toJson()));
    if (version != null) {
      serverVersion.value = version;
      await prefs.setInt(_prefVersionKey, version);
    }
  }

  SettingsDoc currentLocalDoc() {
    final depth = switch (stateService.stepBudget.value) {
      <= 50 => 'quick',
      <= 150 => 'standard',
      _ => 'deep',
    };
    return SettingsDoc(
      schema: 1,
      depth: depth,
      trickyInputs: stateService.tryTrickyInputs.value,
      rotationTest: stateService.rotationTest.value,
      neverTap: List<String>.from(stateService.neverTapWords),
      visionChecks: stateService.visionChecksEnabled.value,
      deleteTestsOlderThanDays: stateService.deleteTestsOlderThanDays.value,
      dismissedTips: List<String>.from(stateService.dismissedTips),
    ).sanitized();
  }

  void _applyToState(SettingsDoc doc) {
    _applyingRemote = true;
    try {
      stateService.stepBudget.value = switch (doc.depth) {
        'standard' => 150,
        'deep' => 400,
        _ => 50,
      };
      stateService.tryTrickyInputs.value = doc.trickyInputs;
      stateService.rotationTest.value = doc.rotationTest;
      stateService.neverTapWords.assignAll(doc.neverTap);
      stateService.visionChecksEnabled.value = doc.visionChecks;
      stateService.deleteTestsOlderThanDays.value =
          doc.deleteTestsOlderThanDays.clamp(1, 365);
      stateService.dismissedTips.assignAll(doc.dismissedTips);
    } finally {
      _applyingRemote = false;
    }
  }

  /// Pulls remote settings when signed in. Never blocks UI or fails loudly offline.
  Future<void> pullSettings() async {
    if (!authService.isLoggedIn) return;
    isSyncing.value = true;
    try {
      final res = await authService.apiClient.dio.get<Map<String, dynamic>>(
        '/me/settings',
      );
      final syncState = SettingsSyncState.fromJson(res.data!);
      _applyToState(syncState.settings);
      await _saveLocalDoc(syncState.settings, version: syncState.version);
      lastSyncError.value = null;
    } on DioException catch (e) {
      lastSyncError.value = ApiError.fromDio(e).userFriendlyMessage();
    } catch (_) {
      // Keep local settings intact.
    } finally {
      isSyncing.value = false;
    }
  }

  /// Debounced push (~2 s) after local changes (§7.4).
  void schedulePush() {
    if (!authService.isLoggedIn) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 2), () {
      unawaited(pushNow());
    });
  }

  /// Pushes current local settings immediately and resolves `409 SETTINGS_CONFLICT`.
  Future<bool> pushNow() async {
    if (!authService.isLoggedIn) return false;
    final snapshot = currentLocalDoc();
    isSyncing.value = true;
    try {
      final res = await authService.apiClient.dio.put<Map<String, dynamic>>(
        '/me/settings',
        data: <String, dynamic>{
          'baseVersion': serverVersion.value,
          'settings': snapshot.toJson(),
        },
      );
      final syncState = SettingsSyncState.fromJson(res.data!);
      await _saveLocalDoc(syncState.settings, version: syncState.version);
      lastSyncError.value = null;
      return true;
    } on DioException catch (e) {
      final err = ApiError.fromDio(e);
      if (err.code == 'SETTINGS_CONFLICT' && err.rawData is Map) {
        final raw = err.rawData as Map<String, dynamic>;
        final remoteVersion = raw['version'] as int?;
        final remoteMap = raw['settings'] as Map<String, dynamic>?;
        if (remoteVersion != null && remoteMap != null) {
          final remoteDoc = SettingsDoc.fromJson(remoteMap);
          _applyToState(remoteDoc);
          await _saveLocalDoc(remoteDoc, version: remoteVersion);
        }
        lastSyncError.value = err.userFriendlyMessage();
        return false;
      }
      lastSyncError.value = err.userFriendlyMessage();
      return false;
    } finally {
      isSyncing.value = false;
    }
  }
}
