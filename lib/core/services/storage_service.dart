import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';

/// Resolved local filesystem paths used by TestPilot.
class StorageDirectories {
  const StorageDirectories({
    required this.documentsPath,
    required this.supportPath,
    required this.databasesPath,
  });

  /// Directory for user-accessible exports and reports.
  final String documentsPath;

  /// Directory for internal application support files.
  final String supportPath;

  /// Root directory managed by `sqflite` for SQLite databases.
  final String databasesPath;

  /// Expected path for the future TestPilot SQLite database file.
  String get databaseFilePath =>
      '$databasesPath/${AppConstants.databaseFileName}';
}

/// Manages local persistence dependencies (`path_provider`, `shared_preferences`,
/// `sqflite`, and `flutter_secure_storage`) for Phase 0 readiness checks.
class StorageService extends GetxService {
  StorageService({
    FlutterSecureStorage? secureStorage,
    Future<StorageDirectories> Function()? directoryResolver,
    Future<SharedPreferences> Function()? preferencesLoader,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
       _directoryResolver = directoryResolver ?? _defaultDirectoryResolver,
       _preferencesLoader =
           preferencesLoader ?? SharedPreferences.getInstance;

  final FlutterSecureStorage _secureStorage;
  final Future<StorageDirectories> Function() _directoryResolver;
  final Future<SharedPreferences> Function() _preferencesLoader;

  StorageDirectories? _directories;
  SharedPreferences? _preferences;
  String? _initializationError;

  /// Resolved storage paths once [initialize] succeeds.
  StorageDirectories? get directories => _directories;

  /// Shared preferences instance once [initialize] succeeds.
  SharedPreferences? get preferences => _preferences;

  /// Secure storage instance backed by Android Keystore on Android 11+.
  FlutterSecureStorage get secureStorage => _secureStorage;

  /// Last initialization error, if storage setup failed (e.g., missing plugins in unit tests).
  String? get initializationError => _initializationError;

  /// Whether local paths and preferences initialized successfully.
  bool get isInitialized =>
      _directories != null &&
      _preferences != null &&
      _initializationError == null;

  /// Resolves application storage directories and initializes preferences.
  Future<void> initialize() async {
    try {
      final dirs = await _directoryResolver();
      final prefs = await _preferencesLoader();
      _directories = dirs;
      _preferences = prefs;
      _initializationError = null;
    } on MissingPluginException catch (e) {
      _initializationError =
          e.message ?? 'Storage plugins are unavailable in this runtime.';
    } on PlatformException catch (e) {
      _initializationError =
          e.message ?? 'Platform error while initializing storage.';
    } on Exception catch (e) {
      _initializationError = e.toString();
    }
  }

  static Future<StorageDirectories> _defaultDirectoryResolver() async {
    final documentsDir = await getApplicationDocumentsDirectory();
    final supportDir = await getApplicationSupportDirectory();
    final dbRoot = await getDatabasesPath();
    return StorageDirectories(
      documentsPath: documentsDir.path,
      supportPath: supportDir.path,
      databasesPath: dbRoot,
    );
  }
}
