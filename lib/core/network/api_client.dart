import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';
import 'api_error.dart';

/// Callback contract for token reading, saving, and session-revoked handling.
abstract class TokenSessionDelegate {
  String? get accessToken;
  Future<String?> readRefreshToken();
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  });
  Future<void> onSessionRevoked();
}

enum _RefreshOutcome { refreshed, revoked, offline }

/// Centralized Dio client for the TestPilot account backend (§10).
///
/// - Attaches `Authorization: Bearer <accessToken>` on protected routes
///   (all `/me*` routes and `POST /auth/logout-all`).
/// - Serializes concurrent `TOKEN_EXPIRED` refreshes with a [Completer] lock so
///   rotating refresh tokens are never reused in parallel.
/// - Preserves offline-first behavior: network errors during refresh never log
///   the user out.
class ApiClient {
  ApiClient({
    required this.tokenDelegate,
    Dio? dio,
    Dio? bareRefreshDio,
  })  : dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: Env.apiBase,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
                sendTimeout: const Duration(seconds: 15),
                headers: const <String, dynamic>{'Accept': 'application/json'},
                validateStatus: (int? s) => s != null && s < 400,
              ),
            ),
        _bareRefreshDio = bareRefreshDio ??
            Dio(
              BaseOptions(
                baseUrl: Env.apiBase,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
                sendTimeout: const Duration(seconds: 15),
                headers: const <String, dynamic>{'Accept': 'application/json'},
                validateStatus: (int? s) => s != null && s < 400,
              ),
            ) {
    _installInterceptors();
  }

  final TokenSessionDelegate tokenDelegate;
  final Dio dio;
  final Dio _bareRefreshDio;

  Completer<_RefreshOutcome>? _refreshing;

  static bool _requiresBearer(String path) {
    if (path == '/auth/logout-all') return true;
    if (path.startsWith('/me')) return true;
    return false;
  }

  void _installInterceptors() {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (RequestOptions options, RequestInterceptorHandler handler) {
          final token = tokenDelegate.accessToken;
          if (token != null && _requiresBearer(options.path)) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (DioException error, ErrorInterceptorHandler handler) async {
          final parsed = ApiError.fromDio(error);
          final req = error.requestOptions;
          debugPrint(
            '[ApiClient] ${req.method} ${req.path} -> '
            'status=${parsed.status} code=${parsed.code} reqId=${parsed.requestId}',
          );
          final canRefresh = _requiresBearer(req.path) &&
              parsed.code == 'TOKEN_EXPIRED' &&
              req.extra['retried'] != true;

          if (canRefresh) {
            final outcome = await _refreshOnce();
            switch (outcome) {
              case _RefreshOutcome.refreshed:
                req.extra['retried'] = true;
                req.headers['Authorization'] =
                    'Bearer ${tokenDelegate.accessToken}';
                try {
                  final response = await dio.fetch<dynamic>(req);
                  return handler.resolve(response);
                } on DioException catch (retryError) {
                  return handler.next(retryError);
                }
              case _RefreshOutcome.revoked:
                await tokenDelegate.onSessionRevoked();
                break;
              case _RefreshOutcome.offline:
                // Offline-safe: do not revoke local session on network failure.
                break;
            }
          }

          handler.next(error);
        },
      ),
    );
  }

  Future<_RefreshOutcome> _refreshOnce() async {
    final inFlight = _refreshing;
    if (inFlight != null) {
      return inFlight.future;
    }

    final completer = Completer<_RefreshOutcome>();
    _refreshing = completer;
    try {
      final rt = await tokenDelegate.readRefreshToken();
      if (rt == null || rt.isEmpty) {
        completer.complete(_RefreshOutcome.revoked);
        return _RefreshOutcome.revoked;
      }

      final response = await _bareRefreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, dynamic>{'refreshToken': rt},
      );
      final data = response.data;
      if (data == null ||
          data['accessToken'] is! String ||
          data['refreshToken'] is! String) {
        completer.complete(_RefreshOutcome.revoked);
        return _RefreshOutcome.revoked;
      }

      // Persist rotated refresh token BEFORE resolving any waiting requests.
      await tokenDelegate.saveTokens(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String,
      );
      completer.complete(_RefreshOutcome.refreshed);
      return _RefreshOutcome.refreshed;
    } on DioException catch (e) {
      final parsed = ApiError.fromDio(e);
      final outcome =
          parsed.isNetwork ? _RefreshOutcome.offline : _RefreshOutcome.revoked;
      completer.complete(outcome);
      return outcome;
    } catch (_) {
      completer.complete(_RefreshOutcome.revoked);
      return _RefreshOutcome.revoked;
    } finally {
      _refreshing = null;
    }
  }
}
