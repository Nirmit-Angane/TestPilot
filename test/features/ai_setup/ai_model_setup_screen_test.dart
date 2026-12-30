import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:testpilot/app/app.dart';
import 'package:testpilot/app/routes/app_routes.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/services/auth_service.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/core/services/public_api_service.dart';
import 'package:testpilot/core/services/settings_sync_service.dart';
import 'package:testpilot/core/services/storage_service.dart';
import 'package:testpilot/core/services/testpilot_state_service.dart';
import 'package:testpilot/features/ai_setup/services/model_manager_service.dart';

class _WidgetMockAdapter implements HttpClientAdapter {
  _WidgetMockAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory tempDir;
  late Directory modelsDir;

  setUp(() async {
    Get.reset();
    Get.testMode = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempDir = await Directory.systemTemp.createTemp('testpilot_ai_screen_');
    modelsDir = Directory('${tempDir.path}/models')..createSync(recursive: true);
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    Get.reset();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  void mockDeviceFreeBytes(
    int freeBytes, {
    List<String> abis = const <String>['arm64-v8a'],
  }) {
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == ChannelConstants.methodDeviceInfo) {
        return <String, Object>{
          'bridgeConnected': true,
          'platform': 'android',
          'manufacturer': 'Google',
          'model': 'Pixel',
          'brand': 'google',
          'device': 'pixel',
          'sdkInt': 35,
          'release': '15',
          'packageName': 'com.smoothoperator.testpilot',
          'supportedAbis': abis,
          'minSdk': 30,
          'targetSdk': 35,
          'freeStorageBytes': freeBytes,
          'externalFilesDir': tempDir.path,
          'methodChannel': ChannelConstants.nativeMethodChannel,
          'eventChannel': ChannelConstants.nativeEventChannel,
        };
      }
      throw MissingPluginException('Not mocked in test: ${call.method}');
    });
  }

  Bindings buildBinding({
    required Dio dio,
    OnDeviceModelSpec spec = OnDeviceModelSpec.gemma4E2b,
  }) {
    return BindingsBuilder<void>(() {
      final nativeBridge = Get.put<NativeBridgeService>(
        NativeBridgeService(),
        permanent: true,
      );
      final storageService = Get.put<StorageService>(
        StorageService(
          directoryResolver: () async => StorageDirectories(
            documentsPath: tempDir.path,
            supportPath: tempDir.path,
            databasesPath: tempDir.path,
          ),
        ),
        permanent: true,
      );
      final stateService = Get.put<TestPilotStateService>(
        TestPilotStateService(
          nativeBridge: nativeBridge,
          storageService: storageService,
        ),
        permanent: true,
      );
      final authService = Get.put<AuthService>(
        AuthService(storageService: storageService),
        permanent: true,
      );
      final publicApi = Get.put<PublicApiService>(
        PublicApiService(dio: dio),
        permanent: true,
      );
      Get.put<SettingsSyncService>(
        SettingsSyncService(
          authService: authService,
          stateService: stateService,
          storageService: storageService,
        ),
        permanent: true,
      );
      Get.put<ModelManagerService>(
        ModelManagerService(
          dio: dio,
          nativeBridge: nativeBridge,
          publicApi: publicApi,
          modelsDirectoryResolver: () async => modelsDir,
          defaultSpec: spec,
          modelLoader: (path, name) async => true,
        ),
        permanent: true,
      );
    });
  }

  testWidgets('C.5 shows ~2.5 GB and 4 GB copy and blocks download when storage < 4 GB',
      (WidgetTester tester) async {
    mockDeviceFreeBytes(2 * 1024 * 1024 * 1024); // 2 GB free (< 4 GB)

    final dio = Dio();
    dio.httpClientAdapter = _WidgetMockAdapter((options) async {
      return ResponseBody.fromString(
        jsonEncode(<String, dynamic>{
          'models': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'decision-llm',
              'version': '2026-12-20',
              'name': 'Gemma 4 E2B (LiteRT-LM)',
              'url': 'https://cdn.example.test/gemma-4-E2B-it.litertlm',
              'sizeBytes': 2481831936,
              'sha256': 'abc123',
              'runtime': 'litert-lm',
              'minFreeStorageBytes': 4294967296,
              'license': 'Apache-2.0',
            },
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      TestPilotApp(
        initialBinding: buildBinding(dio: dio),
        initialRoute: AppRoutes.aiSetup,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('about 2.5 GB'), findsOneWidget);
    expect(find.textContaining('at least 4 GB free'), findsWidgets);
    expect(find.textContaining('1.4 GB'), findsNothing);
    expect(find.text('Need at least 4 GB free'), findsWidgets);
    expect(find.text('Download model'), findsNothing);
    expect(find.text('Continue in rules-only mode'), findsOneWidget);
  });

  for (final (abis, supported) in <(List<String>, bool)>[
    (<String>['armeabi-v7a', 'armeabi'], false),
    (<String>['x86_64'], true),
    (<String>[], true),
  ]) {
    testWidgets('C.5 model download offered for ABIs $abis: $supported',
        (WidgetTester tester) async {
      mockDeviceFreeBytes(8 * 1024 * 1024 * 1024, abis: abis);
      final dio = Dio();
      dio.httpClientAdapter = _WidgetMockAdapter((_) async {
        return ResponseBody.fromString(
          jsonEncode(<String, dynamic>{
            'models': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'decision-llm',
                'version': '1',
                'name': 'Gemma 4 E2B (LiteRT-LM)',
                'url': 'https://cdn.example.test/gemma-4-E2B-it.litertlm',
                'sizeBytes': 2481831936,
                'sha256': 'abc123',
                'runtime': 'litert-lm',
                'minFreeStorageBytes': 4294967296,
                'license': 'Apache-2.0',
              },
            ],
          }),
          200,
        );
      });

      await tester.pumpWidget(
        TestPilotApp(
          initialBinding: buildBinding(dio: dio),
          initialRoute: AppRoutes.aiSetup,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          "This phone can't run the on-device AI. TestPilot will use its built-in rules instead.",
        ),
        supported ? findsNothing : findsOneWidget,
      );
      expect(
        find.text('Download model'),
        supported ? findsOneWidget : findsNothing,
      );
      expect(find.text('Continue in rules-only mode'), findsOneWidget);
      if (!supported) {
        // The service refuses too, so no other caller can start the download.
        final manager = Get.find<ModelManagerService>();
        expect(await manager.downloadManifestModel(), isFalse);
        expect(manager.isDownloading.value, isFalse);
      }
    });
  }

  test('the 32-bit APK is unsupported even on a 64-bit phone', () async {
    ModelManagerService.is32BitApp = true;
    addTearDown(() => ModelManagerService.is32BitApp = false);
    final manager = ModelManagerService();
    expect(await manager.checkDeviceSupport(), isFalse);
    expect(await manager.downloadManifestModel(), isFalse);
  });

  testWidgets('C.5 shows Model ready when adb-staged model exists with matching sizeBytes',
      (WidgetTester tester) async {
    mockDeviceFreeBytes(8 * 1024 * 1024 * 1024);

    final bytes = List<int>.filled(128, 3);
    final modelFile = File('${modelsDir.path}/gemma-4-E2B-it.litertlm');
    modelFile.writeAsBytesSync(bytes);

    final dio = Dio();
    dio.httpClientAdapter = _WidgetMockAdapter((_) async {
      return ResponseBody.fromString('{}', 500);
    });

    const testSpec = OnDeviceModelSpec(
      id: 'decision-llm',
      fileName: 'gemma-4-E2B-it.litertlm',
      displaySizeGb: '2.5 GB',
      expectedSizeBytes: 128,
      minFreeStorageBytes: 4294967296,
      runtimeLabel: 'litert-lm',
    );

    await tester.pumpWidget(
      TestPilotApp(
        initialBinding: buildBinding(dio: dio, spec: testSpec),
        initialRoute: AppRoutes.aiSetup,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Model ready'), findsWidgets);
    expect(find.text('Continue to Home'), findsOneWidget);
    expect(find.text('Download model'), findsNothing);
  });

  testWidgets('C.5 shows Retry button on SHA-256 mismatch and clear offline message when offline',
      (WidgetTester tester) async {
    mockDeviceFreeBytes(8 * 1024 * 1024 * 1024);
    final payload = Uint8List.fromList(utf8.encode('bad-payload'));

    bool failOffline = true;
    final dio = Dio();
    dio.httpClientAdapter = _WidgetMockAdapter((options) async {
      if (failOffline) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Offline',
        );
      }
      if (options.path.contains('manifest.json')) {
        return ResponseBody.fromString(
          jsonEncode(<String, dynamic>{
            'models': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'decision-llm',
                'version': '2026-12-20',
                'name': 'Gemma 4 E2B (LiteRT-LM)',
                'url': 'https://cdn.example.test/gemma-4-E2B-it.litertlm',
                'sizeBytes': payload.length,
                'sha256': sha256.convert(utf8.encode('expected-different')).toString(),
                'runtime': 'litert-lm',
                'minFreeStorageBytes': 4294967296,
                'license': 'Apache-2.0',
              },
            ],
          }),
          200,
        );
      }
      return ResponseBody.fromBytes(
        payload,
        200,
        headers: <String, List<String>>{
          'content-length': <String>['${payload.length}'],
        },
      );
    });

    await tester.pumpWidget(
      TestPilotApp(
        initialBinding: buildBinding(dio: dio),
        initialRoute: AppRoutes.aiSetup,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('offline'), findsWidgets);
    expect(find.text('Retry'), findsOneWidget);

    // Go online and retry: file I/O runs inside runAsync so dart:io futures complete.
    failOffline = false;
    await tester.runAsync(() async {
      await Get.find<ModelManagerService>().retryDownload();
    });
    await tester.pumpAndSettle();

    expect(find.textContaining('SHA-256 checksum mismatch'), findsWidgets);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Continue in rules-only mode'), findsOneWidget);
  });
}
