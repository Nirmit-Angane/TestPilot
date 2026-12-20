import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:testpilot/core/config/env.dart';
import 'package:testpilot/core/services/public_api_service.dart';
import 'package:testpilot/features/ai_setup/services/model_manager_service.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final Future<ResponseBody> Function(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
  ) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options, requestStream);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Directory modelsDir;

  setUp(() async {
    Get.reset();
    Get.testMode = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempDir = await Directory.systemTemp.createTemp('testpilot_model_mgr_');
    modelsDir = Directory('${tempDir.path}/models')..createSync(recursive: true);
  });

  tearDown(() async {
    Get.reset();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  String manifestJsonFor({
    required int sizeBytes,
    required String sha256Hex,
    int minFreeStorageBytes = 4294967296,
    String url = 'https://cdn.example.test/gemma-4-E2B-it.litertlm',
  }) {
    return jsonEncode(<String, dynamic>{
      'models': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'decision-llm',
          'version': '2026-12-20',
          'name': 'Gemma 4 E2B (LiteRT-LM)',
          'url': url,
          'sizeBytes': sizeBytes,
          'sha256': sha256Hex,
          'runtime': 'litert-lm',
          'minFreeStorageBytes': minFreeStorageBytes,
          'license': 'Apache-2.0',
        },
      ],
    });
  }

  test('Env.modelManifestUrl defaults to public R2 manifest URL', () {
    expect(
      Env.modelManifestUrl,
      equals('https://pub-0e006ef62eec4536a8a0a27dce517ace.r2.dev/manifest.json'),
    );
  });

  test('2a: skips download and loads model when file exists with matching sizeBytes', () async {
    final modelFile = File('${modelsDir.path}/gemma-4-E2B-it.litertlm');
    final bytes = Uint8List.fromList(List<int>.filled(64, 7));
    await modelFile.writeAsBytes(bytes);

    int manifestRequests = 0;
    int loadCalls = 0;

    final dio = Dio();
    dio.httpClientAdapter = _MockAdapter((options, _) async {
      manifestRequests += 1;
      return ResponseBody.fromString(
        manifestJsonFor(
          sizeBytes: bytes.length,
          sha256Hex: sha256.convert(bytes).toString(),
        ),
        200,
      );
    });

    final manager = ModelManagerService(
      dio: dio,
      publicApi: PublicApiService(dio: dio),
      modelsDirectoryResolver: () async => modelsDir,
      modelLoader: (path, name) async {
        loadCalls += 1;
        expect(path, equals(modelFile.path));
        return true;
      },
    );

    // Pre-populate manifest size or use exact OnDeviceModelSpec size check:
    // Simulate manifest already fetched OR matching sizeBytes from manifest.
    await manager.fetchRemoteManifest();
    expect(manager.hasStagedModel, isTrue);
    expect(manager.statusMessage.value, equals('Model ready'));
    expect(loadCalls, equals(1));
    expect(manifestRequests, equals(1));
  });

  test('2a: adb-pushed file matching expected sizeBytes skips manifest GET completely', () async {
    final bytes = Uint8List.fromList(List<int>.filled(128, 9));
    final modelFile = File('${modelsDir.path}/gemma-4-E2B-it.litertlm');
    await modelFile.writeAsBytes(bytes);

    int manifestRequests = 0;
    int loadCalls = 0;

    final dio = Dio();
    dio.httpClientAdapter = _MockAdapter((options, _) async {
      manifestRequests += 1;
      return ResponseBody.fromString('{}', 200);
    });

    final manager = ModelManagerService(
      dio: dio,
      publicApi: PublicApiService(dio: dio),
      modelsDirectoryResolver: () async => modelsDir,
      defaultSpec: OnDeviceModelSpec(
        id: OnDeviceModelSpec.gemma4E2b.id,
        fileName: OnDeviceModelSpec.gemma4E2b.fileName,
        displaySizeGb: OnDeviceModelSpec.gemma4E2b.displaySizeGb,
        expectedSizeBytes: bytes.length,
        minFreeStorageBytes: OnDeviceModelSpec.gemma4E2b.minFreeStorageBytes,
        runtimeLabel: OnDeviceModelSpec.gemma4E2b.runtimeLabel,
      ),
      modelLoader: (path, name) async {
        loadCalls += 1;
        return true;
      },
    );

    await manager.initializeSetup(reportedFreeBytes: 6 * 1024 * 1024 * 1024);

    expect(manifestRequests, equals(0));
    expect(loadCalls, equals(1));
    expect(manager.hasStagedModel, isTrue);
    expect(manager.statusMessage.value, equals('Model ready'));
  });

  test('2c: refuses download and shows Need at least 4 GB free when storage is too low', () async {
    int downloadCalls = 0;
    final payload = utf8.encode('hello-model');
    final dio = Dio();
    dio.httpClientAdapter = _MockAdapter((options, _) async {
      if (options.path.contains('manifest.json')) {
        return ResponseBody.fromString(
          manifestJsonFor(
            sizeBytes: payload.length,
            sha256Hex: sha256.convert(payload).toString(),
            minFreeStorageBytes: 4294967296,
          ),
          200,
        );
      }
      downloadCalls += 1;
      return ResponseBody.fromBytes(payload, 200);
    });

    final manager = ModelManagerService(
      dio: dio,
      publicApi: PublicApiService(dio: dio),
      modelsDirectoryResolver: () async => modelsDir,
    );

    // Report 2 GB free (< 4 GB required).
    await manager.initializeSetup(reportedFreeBytes: 2 * 1024 * 1024 * 1024);
    expect(manager.isStorageTooLow, isTrue);
    expect(manager.statusMessage.value, equals('Need at least 4 GB free'));

    final started = await manager.downloadManifestModel();
    expect(started, isFalse);
    expect(downloadCalls, equals(0));
    expect(manager.downloadError.value, equals('Need at least 4 GB free'));
  });

  test('2d + 2f: supports HTTP Range pause and resume then verifies SHA-256 before loading', () async {
    final fullData = Uint8List.fromList(List<int>.generate(1024, (i) => i % 251));
    final expectedHash = sha256.convert(fullData).toString();
    final splitOffset = 400;
    final recordedRangeHeaders = <String?>[];
    int loadCalls = 0;
    final firstChunkArrived = Completer<void>();

    final dio = Dio();
    dio.httpClientAdapter = _MockAdapter((options, _) async {
      if (options.path.contains('manifest.json')) {
        return ResponseBody.fromString(
          manifestJsonFor(
            sizeBytes: fullData.length,
            sha256Hex: expectedHash,
          ),
          200,
        );
      }

      final rangeHeader = options.headers['Range']?.toString();
      recordedRangeHeaders.add(rangeHeader);

      if (rangeHeader == null) {
        final controller = StreamController<Uint8List>();
        controller.add(fullData.sublist(0, splitOffset));
        if (!firstChunkArrived.isCompleted) {
          firstChunkArrived.complete();
        }
        // Keep stream open until paused/cancelled.
        return ResponseBody(
          controller.stream,
          200,
          headers: <String, List<String>>{
            'content-length': <String>['${fullData.length}'],
          },
        );
      }

      expect(rangeHeader, equals('bytes=$splitOffset-'));
      final remaining = fullData.sublist(splitOffset);
      return ResponseBody.fromBytes(
        remaining,
        206,
        headers: <String, List<String>>{
          'content-length': <String>['${remaining.length}'],
          'content-range': <String>[
            'bytes $splitOffset-${fullData.length - 1}/${fullData.length}',
          ],
        },
      );
    });

    final manager = ModelManagerService(
      dio: dio,
      publicApi: PublicApiService(dio: dio),
      modelsDirectoryResolver: () async => modelsDir,
      modelLoader: (path, name) async {
        loadCalls += 1;
        expect(File(path).lengthSync(), equals(fullData.length));
        return true;
      },
    );

    await manager.initializeSetup(reportedFreeBytes: 8 * 1024 * 1024 * 1024);

    // Start download and pause after first chunk arrives.
    final firstDownloadFuture = manager.downloadManifestModel();
    await firstChunkArrived.future;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await manager.pauseDownload();
    final firstOk = await firstDownloadFuture;

    expect(firstOk, isFalse);
    expect(manager.isPaused.value, isTrue);
    expect(loadCalls, equals(0));
    final partFile = File('${modelsDir.path}/gemma-4-E2B-it.litertlm.part');
    expect(partFile.existsSync(), isTrue);
    expect(partFile.lengthSync(), equals(splitOffset));

    // Resume via HTTP Range.
    final resumedOk = await manager.downloadManifestModel();
    expect(resumedOk, isTrue);
    expect(recordedRangeHeaders, equals(<String?>[null, 'bytes=$splitOffset-']));
    expect(loadCalls, equals(1));
    expect(manager.hasStagedModel, isTrue);
    expect(manager.statusMessage.value, equals('Model ready'));
    expect(partFile.existsSync(), isFalse);
    expect(
      File('${modelsDir.path}/gemma-4-E2B-it.litertlm').lengthSync(),
      equals(fullData.length),
    );
  });

  test('2e + 2f: deletes file and never loads model on SHA-256 mismatch', () async {
    final badBytes = Uint8List.fromList(utf8.encode('corrupted-model-bytes'));
    int loadCalls = 0;

    final dio = Dio();
    dio.httpClientAdapter = _MockAdapter((options, _) async {
      if (options.path.contains('manifest.json')) {
        return ResponseBody.fromString(
          manifestJsonFor(
            sizeBytes: badBytes.length,
            sha256Hex: 'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff',
          ),
          200,
        );
      }
      return ResponseBody.fromBytes(
        badBytes,
        200,
        headers: <String, List<String>>{
          'content-length': <String>['${badBytes.length}'],
        },
      );
    });

    final manager = ModelManagerService(
      dio: dio,
      publicApi: PublicApiService(dio: dio),
      modelsDirectoryResolver: () async => modelsDir,
      modelLoader: (path, name) async {
        loadCalls += 1;
        return true;
      },
    );

    await manager.initializeSetup(reportedFreeBytes: 8 * 1024 * 1024 * 1024);
    final ok = await manager.downloadManifestModel();

    expect(ok, isFalse);
    expect(loadCalls, equals(0));
    expect(manager.hasStagedModel, isFalse);
    expect(manager.downloadError.value, contains('SHA-256 checksum mismatch'));
    expect(File('${modelsDir.path}/gemma-4-E2B-it.litertlm').existsSync(), isFalse);
    expect(File('${modelsDir.path}/gemma-4-E2B-it.litertlm.part').existsSync(), isFalse);
  });

  test('4: offline manifest error surfaces clear message and allows rules-only mode', () async {
    final dio = Dio();
    dio.httpClientAdapter = _MockAdapter((options, _) async {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'No internet connection',
      );
    });

    final manager = ModelManagerService(
      dio: dio,
      publicApi: PublicApiService(dio: dio),
      modelsDirectoryResolver: () async => modelsDir,
    );

    await manager.initializeSetup(reportedFreeBytes: 8 * 1024 * 1024 * 1024);
    expect(manager.hasStagedModel, isFalse);
    expect(manager.manifestError.value, isNotNull);
    expect(manager.manifestError.value!.toLowerCase(), contains('offline'));
  });
}
