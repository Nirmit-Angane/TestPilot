import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../config/env.dart';
import '../models/backend_models.dart';
import '../network/api_error.dart';

/// Client for unauthenticated public endpoints (`/health`, `/model/manifest`,
/// `/app/latest`) per Integration Guide §14.
class PublicApiService extends GetxService {
  PublicApiService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: Env.apiBase,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
                sendTimeout: const Duration(seconds: 15),
                headers: const <String, dynamic>{'Accept': 'application/json'},
                validateStatus: (int? s) => s != null && s < 400,
              ),
            );

  final Dio _dio;

  final Rxn<AppLatestInfo> latestAppInfo = Rxn<AppLatestInfo>();
  final RxBool isUpdateAvailable = false.obs;
  final RxBool isForceUpdateRequired = false.obs;

  Future<bool> checkHealth() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/health');
      return res.data?['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  Future<List<ManifestModelEntry>> fetchModelManifest() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/model/manifest');
      final list = (res.data?['models'] as List<dynamic>?) ?? const <dynamic>[];
      return list
          .map(
            (dynamic e) =>
                ManifestModelEntry.fromJson(e as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<AppLatestInfo?> checkForAppUpdate() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/app/latest');
      final info = AppLatestInfo.fromJson(res.data ?? <String, dynamic>{});
      latestAppInfo.value = info;

      try {
        final pkg = await PackageInfo.fromPlatform();
        final currentCode = int.tryParse(pkg.buildNumber) ?? 1;
        isForceUpdateRequired.value =
            currentCode < info.minSupportedVersionCode;
        isUpdateAvailable.value = currentCode < info.versionCode;
      } catch (_) {
        // Ignore in host tests without package_info_plus plugin.
      }
      return info;
    } catch (_) {
      return null;
    }
  }
}
