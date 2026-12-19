import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/features/apk_manager/services/apk_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory tempDir;
  late ApkService apkService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('testpilot_apk_test_');
    apkService = ApkService(nativeBridge: NativeBridgeService());
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ApkService', () {
    test('rejects non-apk files and missing files', () async {
      final invalidExt = await apkService.validateApkFile('${tempDir.path}/app.txt');
      expect(invalidExt.isValid, isFalse);

      final missing = await apkService.validateApkFile('${tempDir.path}/missing.apk');
      expect(missing.isValid, isFalse);
    });

    test('rejects empty 0-byte apk file', () async {
      final emptyApk = File('${tempDir.path}/empty.apk');
      await emptyApk.writeAsBytes(<int>[]);

      final res = await apkService.validateApkFile(emptyApk.path);
      expect(res.isValid, isFalse);
    });

    test('inspectApk parses native PackageManager metadata when available', () async {
      final validApk = File('${tempDir.path}/buggyshop.apk');
      await validApk.writeAsBytes(<int>[1, 2, 3, 4]);

      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == ChannelConstants.methodInspectApk) {
          return <String, Object?>{
            'filePath': validApk.path,
            'fileSizeBytes': 4,
            'appName': 'BuggyShop',
            'packageName': 'com.example.buggyshop',
            'versionName': '1.0.3',
            'versionCode': 3,
            'minSdk': 30,
            'isInstalled': true,
            'metadataResolvedNatively': true,
          };
        }
        return null;
      });

      final result = await apkService.inspectApk(validApk.path);
      expect(result.metadata.appName, equals('BuggyShop'));
      expect(result.metadata.packageName, equals('com.example.buggyshop'));
      expect(result.metadata.minSdk, equals(30));
      expect(result.metadata.isInstalled, isTrue);
      expect(result.nativeWarning, isNull);
    });
  });
}
