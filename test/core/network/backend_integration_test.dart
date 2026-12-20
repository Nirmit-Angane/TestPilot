import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:testpilot/core/models/backend_models.dart';
import 'package:testpilot/core/network/api_client.dart';
import 'package:testpilot/core/network/api_error.dart';
import 'package:testpilot/core/services/auth_service.dart';
import 'package:testpilot/core/services/storage_service.dart';

class _FakeTokenDelegate implements TokenSessionDelegate {
  _FakeTokenDelegate({
    this.initialAccessToken,
    this.initialRefreshToken,
  })  : _accessToken = initialAccessToken,
        _refreshToken = initialRefreshToken;

  final String? initialAccessToken;
  final String? initialRefreshToken;

  String? _accessToken;
  String? _refreshToken;
  int revokedCount = 0;
  final List<String> savedRefreshTokens = <String>[];

  @override
  String? get accessToken => _accessToken;

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    savedRefreshTokens.add(refreshToken);
  }

  @override
  Future<void> onSessionRevoked() async {
    revokedCount += 1;
    _accessToken = null;
    _refreshToken = null;
  }
}

typedef _AdapterHandler = Future<ResponseBody> Function(
  RequestOptions options,
  Stream<Uint8List>? requestStream,
);

class _MockHttpClientAdapter implements HttpClientAdapter {
  _MockHttpClientAdapter(this.handler);

  final _AdapterHandler handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options, requestStream);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(
  int status,
  Object body, {
  Map<String, List<String>>? headers,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>['application/json'],
      ...?headers,
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    Get.testMode = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(Get.reset);

  group('ApiError.fromDio', () {
    test('parses network failure when response is null', () {
      final req = RequestOptions(path: '/me');
      final err = ApiError.fromDio(
        DioException(requestOptions: req, type: DioExceptionType.connectionError),
      );
      expect(err.code, 'NETWORK');
      expect(err.isNetwork, isTrue);
    });

    test('parses structured backend error with fields', () {
      final req = RequestOptions(path: '/auth/signup');
      final res = Response<dynamic>(
        requestOptions: req,
        statusCode: 422,
        headers: Headers.fromMap(<String, List<String>>{
          'x-request-id': <String>['req_123'],
        }),
        data: <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'VALIDATION_ERROR',
            'message': 'Invalid input',
            'fields': <String, dynamic>{'email': 'Invalid email format'},
          },
        },
      );
      final err = ApiError.fromDio(
        DioException(
          requestOptions: req,
          response: res,
          type: DioExceptionType.badResponse,
        ),
      );
      expect(err.status, 422);
      expect(err.code, 'VALIDATION_ERROR');
      expect(err.fields['email'], 'Invalid email format');
      expect(err.requestId, 'req_123');
    });

    test('handles plain-text 429 rate-limit response without crashing', () {
      final req = RequestOptions(path: '/auth/login');
      final res = Response<dynamic>(
        requestOptions: req,
        statusCode: 429,
        headers: Headers.fromMap(<String, List<String>>{
          'retry-after': <String>['120'],
        }),
        data: 'Too many requests, please try again later.',
      );
      final err = ApiError.fromDio(
        DioException(
          requestOptions: req,
          response: res,
          type: DioExceptionType.badResponse,
        ),
      );
      expect(err.status, 429);
      expect(err.code, 'RATE_LIMITED');
      expect(err.retryAfterSec, 120);
      expect(err.isRateLimited, isTrue);
    });
  });

  group('SettingsDoc', () {
    test('round-trips and enforces schema whitelist constraints', () {
      final longList = List<String>.generate(
        60,
        (int i) => 'word_${i}_${'x' * 45}',
      );
      final doc = SettingsDoc(
        depth: 'invalid_depth',
        trickyInputs: false,
        rotationTest: true,
        neverTap: longList,
        visionChecks: true,
        deleteTestsOlderThanDays: 999,
        dismissedTips: longList,
      );

      final json = doc.toJson();
      expect(json['schema'], 1);
      final testDefaults = json['testDefaults'] as Map<String, dynamic>;
      expect(testDefaults['depth'], 'quick');
      expect((testDefaults['neverTap'] as List<dynamic>).length, 50);
      expect((testDefaults['neverTap'] as List<dynamic>).first.toString().length, 40);
      expect((json['privacy'] as Map<String, dynamic>)['deleteTestsOlderThanDays'], 365);
      expect(((json['ui'] as Map<String, dynamic>)['dismissedTips'] as List<dynamic>).length, 50);
    });
  });

  group('ManifestModelEntry', () {
    test('flags placeholder all-zero sha256 or example domain', () {
      const placeholder = ManifestModelEntry(
        id: 'decision-llm',
        name: 'TestPilot Decision LLM',
        version: '2026-12-19',
        sizeBytes: 1503238553,
        sha256: '00000000000000000000000000000000',
        url: 'https://models.example.com/decision-llm.bin',
        runtime: 'llama.cpp',
        minFreeStorageBytes: 2147483648,
        license: 'Apache-2.0',
      );
      expect(placeholder.isPlaceholder, isTrue);

      const real = ManifestModelEntry(
        id: 'decision-llm',
        name: 'TestPilot Decision LLM',
        version: '2026-12-20',
        sizeBytes: 1503238553,
        sha256: 'a1b2c3d4e5f6',
        url: 'https://cdn.testpilot.app/models/decision-llm.bin',
        runtime: 'llama.cpp',
        minFreeStorageBytes: 2147483648,
        license: 'Apache-2.0',
      );
      expect(real.isPlaceholder, isFalse);
    });
  });

  group('ApiClient refresh interceptor', () {
    test('single-flight lock deduplicates concurrent 401 TOKEN_EXPIRED refreshes', () async {
      final delegate = _FakeTokenDelegate(
        initialAccessToken: 'expired_access',
        initialRefreshToken: 'rt_1',
      );

      int refreshCalls = 0;
      String? capturedAuthHeaderOnLogoutAll;
      String? capturedAuthHeaderOnLogin;

      final mainDio = Dio(
        BaseOptions(
          baseUrl: 'https://mock.test/v1',
          validateStatus: (int? s) => s != null && s < 400,
        ),
      );
      mainDio.httpClientAdapter = _MockHttpClientAdapter((options, _) async {
        if (options.path == '/auth/login') {
          capturedAuthHeaderOnLogin = options.headers['Authorization'] as String?;
          return _jsonBody(200, <String, dynamic>{'ok': true});
        }
        if (options.path == '/auth/logout-all') {
          capturedAuthHeaderOnLogoutAll =
              options.headers['Authorization'] as String?;
          return ResponseBody.fromString('', 204);
        }
        final authHeader = options.headers['Authorization'] as String?;
        if (authHeader == 'Bearer expired_access') {
          return _jsonBody(401, <String, dynamic>{
            'error': <String, dynamic>{
              'code': 'TOKEN_EXPIRED',
              'message': 'Expired',
            },
          });
        }
        if (authHeader == 'Bearer fresh_access') {
          return _jsonBody(200, <String, dynamic>{'path': options.path});
        }
        return _jsonBody(500, <String, dynamic>{});
      });

      final bareDio = Dio(
        BaseOptions(
          baseUrl: 'https://mock.test/v1',
          validateStatus: (int? s) => s != null && s < 400,
        ),
      );
      bareDio.httpClientAdapter = _MockHttpClientAdapter((options, _) async {
        refreshCalls += 1;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return _jsonBody(200, <String, dynamic>{
          'accessToken': 'fresh_access',
          'refreshToken': 'rt_2',
          'expiresIn': 900,
        });
      });

      final client = ApiClient(
        tokenDelegate: delegate,
        dio: mainDio,
        bareRefreshDio: bareDio,
      );

      final results = await Future.wait<Response<dynamic>>(<Future<Response<dynamic>>>[
        client.dio.get<dynamic>('/me'),
        client.dio.get<dynamic>('/me/settings'),
      ]);

      expect(refreshCalls, 1);
      expect(delegate.savedRefreshTokens, <String>['rt_2']);
      expect(results[0].data['path'], '/me');
      expect(results[1].data['path'], '/me/settings');

      // Verify Bearer rules: /auth/login has NO Bearer; /auth/logout-all DOES.
      await client.dio.post<dynamic>('/auth/login', data: <String, dynamic>{});
      await client.dio.post<dynamic>('/auth/logout-all');
      expect(capturedAuthHeaderOnLogin, isNull);
      expect(capturedAuthHeaderOnLogoutAll, 'Bearer fresh_access');
    });

    test('calls onSessionRevoked when refresh fails with SESSION_REVOKED', () async {
      final delegate = _FakeTokenDelegate(
        initialAccessToken: 'expired_access',
        initialRefreshToken: 'rt_revoked',
      );

      final mainDio = Dio(
        BaseOptions(
          baseUrl: 'https://mock.test/v1',
          validateStatus: (int? s) => s != null && s < 400,
        ),
      );
      mainDio.httpClientAdapter = _MockHttpClientAdapter((_, _) async {
        return _jsonBody(401, <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'TOKEN_EXPIRED',
            'message': 'Expired',
          },
        });
      });

      final bareDio = Dio(
        BaseOptions(
          baseUrl: 'https://mock.test/v1',
          validateStatus: (int? s) => s != null && s < 400,
        ),
      );
      bareDio.httpClientAdapter = _MockHttpClientAdapter((_, _) async {
        return _jsonBody(401, <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'SESSION_REVOKED',
            'message': 'Revoked',
          },
        });
      });

      final client = ApiClient(
        tokenDelegate: delegate,
        dio: mainDio,
        bareRefreshDio: bareDio,
      );

      await expectLater(
        client.dio.get<dynamic>('/me'),
        throwsA(isA<DioException>()),
      );
      expect(delegate.revokedCount, 1);
    });

    test('does NOT revoke session when refresh fails with network error', () async {
      final delegate = _FakeTokenDelegate(
        initialAccessToken: 'expired_access',
        initialRefreshToken: 'rt_valid',
      );

      final mainDio = Dio(
        BaseOptions(
          baseUrl: 'https://mock.test/v1',
          validateStatus: (int? s) => s != null && s < 400,
        ),
      );
      mainDio.httpClientAdapter = _MockHttpClientAdapter((_, _) async {
        return _jsonBody(401, <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'TOKEN_EXPIRED',
            'message': 'Expired',
          },
        });
      });

      final bareDio = Dio(
        BaseOptions(
          baseUrl: 'https://mock.test/v1',
          validateStatus: (int? s) => s != null && s < 400,
        ),
      );
      bareDio.httpClientAdapter = _MockHttpClientAdapter((options, _) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });

      final client = ApiClient(
        tokenDelegate: delegate,
        dio: mainDio,
        bareRefreshDio: bareDio,
      );

      await expectLater(
        client.dio.get<dynamic>('/me'),
        throwsA(isA<DioException>()),
      );
      expect(delegate.revokedCount, 0);
      expect(await delegate.readRefreshToken(), 'rt_valid');
    });
  });

  group('AuthService guest offline guarantee', () {
    test('setContinueWithoutAccount sets local flag without network calls', () async {
      final storage = StorageService(
        directoryResolver: () async => const StorageDirectories(
          documentsPath: '/tmp/docs',
          supportPath: '/tmp/support',
          databasesPath: '/tmp/db',
        ),
      );
      await storage.initialize();

      int networkCalls = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://mock.test/v1'));
      dio.httpClientAdapter = _MockHttpClientAdapter((_, _) async {
        networkCalls += 1;
        return _jsonBody(200, <String, dynamic>{});
      });

      final auth = AuthService(
        storageService: storage,
        customDio: dio,
      );

      await auth.setContinueWithoutAccount(true);
      final outcome = await auth.bootstrap();

      expect(outcome, BootstrapOutcome.guest);
      expect(auth.continueWithoutAccount.value, isTrue);
      expect(networkCalls, 0);
    });
  });
}
