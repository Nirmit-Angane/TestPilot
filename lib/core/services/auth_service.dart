import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart' hide Response;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/routes/app_routes.dart';
import '../config/env.dart';
import '../models/backend_models.dart';
import '../network/api_client.dart';
import '../network/api_error.dart';
import '../utils/device_info_helper.dart';
import 'storage_service.dart';
import 'testpilot_state_service.dart';

/// Outcome of [AuthService.bootstrap] on app startup.
enum BootstrapOutcome {
  authenticated,
  offlineAuthenticated,
  sessionRevoked,
  guest,
  signedOut,
}

/// Manages TestPilot account authentication, tokens, social OAuth, and `/me` calls.
///
/// Offline-first invariant:
/// - "Continue without an account" never touches the backend.
/// - Network errors never log a signed-in user out.
/// - Access token stays in memory only; refresh token lives in Android Keystore.
class AuthService extends GetxService implements TokenSessionDelegate {
  AuthService({
    this.storageService,
    Future<String> Function()? deviceNameResolver,
    Future<bool> Function(Uri url)? urlLauncher,
    Dio? customDio,
    Dio? customBareRefreshDio,
  })  : _deviceNameResolver = deviceNameResolver ?? resolveDeviceName,
        _urlLauncher = urlLauncher ?? _defaultLaunchUrl {
    apiClient = ApiClient(
      tokenDelegate: this,
      dio: customDio,
      bareRefreshDio: customBareRefreshDio,
    );
  }

  static const String _refreshTokenKey = 'refresh_token';
  static const String _cachedUserKey = 'auth_cached_user_v1';
  static const String _continueWithoutAccountKey = 'continue_without_account';

  final StorageService? storageService;
  final Future<String> Function() _deviceNameResolver;
  final Future<bool> Function(Uri url) _urlLauncher;

  late final ApiClient apiClient;

  /// Access token kept in memory only (15 min lifetime).
  String? _accessToken;
  String? _sessionId;
  String? _pendingGithubState;
  bool _isCompletingGithub = false;
  bool _googleInitialized = false;

  final Rxn<AppUser> user = Rxn<AppUser>();
  final RxBool continueWithoutAccount = false.obs;
  final RxBool isOffline = false.obs;
  final RxnString authBannerMessage = RxnString();

  /// Optional callback fired right after a session is established (e.g. pull settings).
  VoidCallback? onSessionEstablished;

  /// Optional callback fired when deep link completes GitHub sign-in while UI awaits.
  void Function(AppUser user)? onGithubAuthSuccess;
  void Function(ApiError error)? onGithubAuthError;

  @override
  String? get accessToken => _accessToken;

  String? get sessionId => _sessionId;
  bool get isLoggedIn => user.value != null;
  bool get hasPendingGithubSignIn => _pendingGithubState != null;
  bool get isCompletingGithub => _isCompletingGithub;

  FlutterSecureStorage get _secure =>
      storageService?.secureStorage ?? const FlutterSecureStorage();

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
  Future<String?> readRefreshToken() async {
    try {
      return await _secure.read(key: _refreshTokenKey);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _accessToken = accessToken;
    try {
      await _secure.write(key: _refreshTokenKey, value: refreshToken);
    } on MissingPluginException {
      // Ignore in widget tests without secure storage plugin.
    } on PlatformException {
      // Ignore platform errors gracefully.
    }
  }

  @override
  Future<void> onSessionRevoked() async {
    await forceLogout(reason: 'Your session expired. Log in again.');
  }

  /// Stores tokens + user from `/auth/login`, `/auth/verify-email`, `/auth/google`,
  /// or `/auth/github/exchange`.
  Future<AppUser> saveSession(Map<String, dynamic> json) async {
    await saveTokens(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
    );
    _sessionId = json['sessionId'] as String?;
    final parsedUser = AppUser.fromJson(json['user'] as Map<String, dynamic>);
    await _setUser(parsedUser);
    await setContinueWithoutAccount(false);
    isOffline.value = false;
    authBannerMessage.value = null;
    onSessionEstablished?.call();
    return parsedUser;
  }

  Future<void> _setUser(AppUser? nextUser) async {
    user.value = nextUser;
    _syncLegacyState(nextUser);

    final prefs = await _prefs();
    if (prefs != null) {
      if (nextUser == null) {
        await prefs.remove(_cachedUserKey);
      } else {
        await prefs.setString(_cachedUserKey, jsonEncode(nextUser.toJson()));
      }
    }
  }

  void _syncLegacyState(AppUser? nextUser) {
    if (!Get.isRegistered<TestPilotStateService>()) return;
    final state = Get.find<TestPilotStateService>();
    if (nextUser != null) {
      state.isLoggedIn.value = true;
      state.isGuestMode.value = false;
      state.userName.value = nextUser.name;
      state.userEmail.value = nextUser.email;
    } else {
      state.isLoggedIn.value = false;
      state.isGuestMode.value = continueWithoutAccount.value;
    }
  }

  Future<void> setContinueWithoutAccount(bool enabled) async {
    continueWithoutAccount.value = enabled;
    final prefs = await _prefs();
    await prefs?.setBool(_continueWithoutAccountKey, enabled);
    if (Get.isRegistered<TestPilotStateService>()) {
      final state = Get.find<TestPilotStateService>();
      state.isGuestMode.value = enabled || !isLoggedIn;
      if (enabled && !isLoggedIn) {
        state.isLoggedIn.value = false;
      }
    }
  }

  /// Bootstraps session state on app launch (§3, §11, §15.4).
  Future<BootstrapOutcome> bootstrap() async {
    final prefs = await _prefs();
    final guestFlag = prefs?.getBool(_continueWithoutAccountKey) ?? false;
    continueWithoutAccount.value = guestFlag;

    final rt = await readRefreshToken();
    if (rt == null || rt.isEmpty) {
      return guestFlag ? BootstrapOutcome.guest : BootstrapOutcome.signedOut;
    }

    try {
      final refreshRes = await _bareRefreshPost(rt);
      await saveTokens(
        accessToken: refreshRes['accessToken'] as String,
        refreshToken: refreshRes['refreshToken'] as String,
      );
      await fetchMe();
      isOffline.value = false;
      onSessionEstablished?.call();
      return BootstrapOutcome.authenticated;
    } on ApiError catch (e) {
      if (e.code == 'SESSION_REVOKED' || e.status == 401) {
        await _clearLocalSession();
        authBannerMessage.value = 'Your session expired. Log in again.';
        return BootstrapOutcome.sessionRevoked;
      }
      // Network or transient server cold-start error -> keep signed in locally.
      isOffline.value = true;
      await _restoreCachedUser();
      if (user.value != null) {
        return BootstrapOutcome.offlineAuthenticated;
      }
      return BootstrapOutcome.offlineAuthenticated;
    }
  }

  Future<Map<String, dynamic>> _bareRefreshPost(String refreshToken) async {
    try {
      final bare = Dio(
        BaseOptions(
          baseUrl: Env.apiBase,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 15),
          headers: const <String, dynamic>{'Accept': 'application/json'},
          validateStatus: (int? s) => s != null && s < 400,
        ),
      );
      final res = await bare.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, dynamic>{'refreshToken': refreshToken},
      );
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<void> _restoreCachedUser() async {
    final prefs = await _prefs();
    final raw = prefs?.getString(_cachedUserKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final cached = AppUser.fromJson(map);
      user.value = cached;
      _syncLegacyState(cached);
    } catch (_) {
      // Ignore corrupt cache.
    }
  }

  // ---------------------------------------------------------------------------
  // Auth endpoints (/v1/auth/*)
  // ---------------------------------------------------------------------------

  Future<SignupCodeResponse> signup({
    required String name,
    required String email,
    required String password,
    required bool acceptedTerms,
  }) async {
    try {
      final res = await apiClient.dio.post<Map<String, dynamic>>(
        '/auth/signup',
        data: <String, dynamic>{
          'name': name.trim(),
          'email': email.trim().toLowerCase(),
          'password': password,
          'acceptedTerms': acceptedTerms,
        },
      );
      final data = res.data ?? <String, dynamic>{};
      return SignupCodeResponse(
        email: (data['email'] as String?) ?? email.trim().toLowerCase(),
        resendAvailableInSec: (data['resendAvailableInSec'] as int?) ?? 60,
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<AppUser> verifyEmail({
    required String email,
    required String code,
  }) async {
    try {
      final device = await _deviceNameResolver();
      final res = await apiClient.dio.post<Map<String, dynamic>>(
        '/auth/verify-email',
        data: <String, dynamic>{
          'email': email.trim().toLowerCase(),
          'code': code.trim(),
          'deviceName': device,
        },
      );
      return await saveSession(res.data!);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<int> resendCode({required String email}) async {
    try {
      final res = await apiClient.dio.post<Map<String, dynamic>>(
        '/auth/resend-code',
        data: <String, dynamic>{'email': email.trim().toLowerCase()},
      );
      return (res.data?['resendAvailableInSec'] as int?) ?? 60;
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<AppUser> login({
    required String email,
    required String password,
    required bool keepLoggedIn,
  }) async {
    try {
      final device = await _deviceNameResolver();
      final res = await apiClient.dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: <String, dynamic>{
          'email': email.trim().toLowerCase(),
          'password': password,
          'keepLoggedIn': keepLoggedIn,
          'deviceName': device,
        },
      );
      return await saveSession(res.data!);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// Google Sign-In flow (§8). Returns `null` if the user cancelled.
  Future<AppUser?> signInWithGoogle() async {
    try {
      if (Env.googleWebClientId.trim().isEmpty) {
        throw ApiError(
          null,
          'SOCIAL_TOKEN_INVALID',
          'Google sign-in is not configured in this build (missing GOOGLE_WEB_CLIENT_ID).',
        );
      }
      if (!_googleInitialized) {
        debugPrint(
          '[AuthService] Initializing GoogleSignIn with serverClientId=${Env.googleWebClientId.trim()}',
        );
        await GoogleSignIn.instance.initialize(
          serverClientId: Env.googleWebClientId.trim(),
        );
        _googleInitialized = true;
      }

      debugPrint('[AuthService] Calling GoogleSignIn.instance.authenticate()');
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      debugPrint(
        '[AuthService] authenticate() returned email=${account.email}, idTokenLen=${idToken?.length ?? 0}',
      );
      if (idToken == null || idToken.isEmpty) {
        throw ApiError(
          null,
          'SOCIAL_TOKEN_INVALID',
          'Google sign-in did not return an ID token.',
        );
      }

      final device = await _deviceNameResolver();
      debugPrint('[AuthService] Posting idToken to ${Env.apiBase}/auth/google');
      final res = await apiClient.dio.post<Map<String, dynamic>>(
        '/auth/google',
        data: <String, dynamic>{
          'idToken': idToken,
          'deviceName': device,
        },
      );
      debugPrint('[AuthService] /auth/google succeeded');
      return await saveSession(res.data!);
    } on GoogleSignInException catch (e) {
      debugPrint(
        '[AuthService] GoogleSignInException code=${e.code.name} description=${e.description}',
      );
      if (e.code == GoogleSignInExceptionCode.canceled &&
          (e.description == null || e.description!.trim().isEmpty)) {
        return null;
      }
      throw ApiError(
        null,
        'SOCIAL_TOKEN_INVALID',
        '${e.description ?? 'Google sign-in did not complete.'} (${e.code.name})',
      );
    } on DioException catch (e) {
      debugPrint('[AuthService] DioException during Google sign-in: ${e.message}');
      throw ApiError.fromDio(e);
    } on ApiError {
      rethrow;
    } catch (e) {
      debugPrint('[AuthService] Unexpected error during Google sign-in: $e');
      throw ApiError(
        null,
        'SOCIAL_TOKEN_INVALID',
        'Google sign-in failed: $e',
      );
    }
  }

  /// Step 1–2 of GitHub OAuth sign-in (§9): open browser to `/auth/github/start`.
  Future<void> startGitHubSignIn() async {
    final state = _generateRandomState();
    _pendingGithubState = state;
    final url = Uri.parse(
      '${Env.apiBase}/auth/github/start',
    ).replace(queryParameters: <String, String>{'state': state});

    try {
      final launched = await _urlLauncher(url);
      if (!launched) {
        _pendingGithubState = null;
        throw ApiError(
          null,
          'UNKNOWN',
          'Could not open browser for GitHub sign-in.',
        );
      }
    } on ApiError {
      rethrow;
    } catch (e) {
      _pendingGithubState = null;
      throw ApiError(
        null,
        'UNKNOWN',
        'Could not open browser for GitHub sign-in: $e',
      );
    }
  }

  /// Step 4 of GitHub OAuth sign-in (§9): exchange one-time `code` + memory `state`.
  Future<AppUser?> completeGitHubSignIn(String code) async {
    final state = _pendingGithubState;
    if (state == null || state.isEmpty) return null;
    _pendingGithubState = null;
    _isCompletingGithub = true;

    try {
      final device = await _deviceNameResolver();
      final res = await apiClient.dio.post<Map<String, dynamic>>(
        '/auth/github/exchange',
        data: <String, dynamic>{
          'code': code,
          'state': state,
          'deviceName': device,
        },
      );
      final signedIn = await saveSession(res.data!);
      onGithubAuthSuccess?.call(signedIn);
      return signedIn;
    } on DioException catch (e) {
      final err = ApiError.fromDio(e);
      onGithubAuthError?.call(err);
      throw err;
    } finally {
      _isCompletingGithub = false;
    }
  }

  void clearPendingGithubSignIn() {
    _pendingGithubState = null;
  }

  Future<void> forgotPassword({required String email}) async {
    try {
      await apiClient.dio.post<void>(
        '/auth/forgot-password',
        data: <String, dynamic>{'email': email.trim().toLowerCase()},
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<void> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    try {
      await apiClient.dio.post<void>(
        '/auth/reset-password',
        data: <String, dynamic>{
          'token': token,
          'newPassword': newPassword,
        },
      );
      await _clearLocalSession();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<void> logout() async {
    final rt = await readRefreshToken();
    if (rt != null && rt.isNotEmpty) {
      try {
        await apiClient.dio.post<void>(
          '/auth/logout',
          data: <String, dynamic>{'refreshToken': rt},
        );
      } catch (_) {
        // Offline-safe: always clear local session even if request fails.
      }
    }
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}
    await _clearLocalSession();
  }

  Future<void> logoutAll() async {
    try {
      await apiClient.dio.post<void>('/auth/logout-all');
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
    await _clearLocalSession();
  }

  Future<void> forceLogout({String? reason}) async {
    await _clearLocalSession();
    authBannerMessage.value = reason ?? 'Your session expired. Log in again.';
    if (Get.testMode && Get.key.currentContext == null) return;
    if (Get.currentRoute != AppRoutes.login) {
      Get.offAllNamed<void>(AppRoutes.login);
    }
  }

  Future<void> _clearLocalSession() async {
    _accessToken = null;
    _sessionId = null;
    _pendingGithubState = null;
    isOffline.value = false;
    try {
      await _secure.delete(key: _refreshTokenKey);
    } on MissingPluginException {
      // Ignore in unit tests.
    } on PlatformException {
      // Ignore.
    }
    await _setUser(null);
  }

  // ---------------------------------------------------------------------------
  // Account endpoints (/v1/me*)
  // ---------------------------------------------------------------------------

  Future<AppUser> fetchMe() async {
    try {
      final res = await apiClient.dio.get<Map<String, dynamic>>('/me');
      final fetched = AppUser.fromJson(
        res.data!['user'] as Map<String, dynamic>,
      );
      await _setUser(fetched);
      isOffline.value = false;
      return fetched;
    } on DioException catch (e) {
      final err = ApiError.fromDio(e);
      if (err.code == 'SESSION_REVOKED') {
        await forceLogout(reason: err.userFriendlyMessage());
      }
      throw err;
    }
  }

  Future<AppUser> updateName(String name) async {
    try {
      final res = await apiClient.dio.patch<Map<String, dynamic>>(
        '/me',
        data: <String, dynamic>{'name': name.trim()},
      );
      final updated = AppUser.fromJson(
        res.data!['user'] as Map<String, dynamic>,
      );
      await _setUser(updated);
      return updated;
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await apiClient.dio.post<void>(
        '/me/password',
        data: <String, dynamic>{
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<List<LinkedIdentity>> fetchIdentities() async {
    try {
      final res = await apiClient.dio.get<List<dynamic>>('/me/identities');
      final list = res.data ?? const <dynamic>[];
      return list
          .map((dynamic e) => LinkedIdentity.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<List<UserSession>> fetchSessions() async {
    try {
      final res = await apiClient.dio.get<List<dynamic>>('/me/sessions');
      final list = res.data ?? const <dynamic>[];
      return list
          .map((dynamic e) => UserSession.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Future<void> revokeSession(String id) async {
    try {
      await apiClient.dio.delete<void>('/me/sessions/$id');
    } on DioException catch (e) {
      final err = ApiError.fromDio(e);
      if (err.code == 'NOT_FOUND') return; // §6.1: ignore & refresh list
      throw err;
    }
  }

  Future<void> deleteAccount({String? password}) async {
    try {
      await apiClient.dio.delete<void>(
        '/me',
        data: <String, dynamic>{
          'confirm': 'DELETE',
          if (password != null && password.isNotEmpty) 'password': password,
        },
      );
      await _clearLocalSession();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  static String _generateRandomState() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static Future<bool> _defaultLaunchUrl(Uri url) {
    return launchUrl(url, mode: LaunchMode.externalApplication);
  }
}
