/// Diagnostic metadata returned by the Android native bridge smoke test.
class NativeDeviceInfo {
  const NativeDeviceInfo({
    required this.bridgeConnected,
    required this.platform,
    required this.manufacturer,
    required this.model,
    required this.brand,
    required this.device,
    required this.sdkInt,
    required this.release,
    required this.packageName,
    required this.supportedAbis,
    required this.minSdk,
    required this.targetSdk,
    required this.methodChannel,
    required this.eventChannel,
    this.freeStorageBytes = 0,
    this.externalFilesDir = '',
  });

  /// Constructs a [NativeDeviceInfo] from a platform channel payload map.
  factory NativeDeviceInfo.fromMap(Map<Object?, Object?> map) {
    final rawAbis = map['supportedAbis'];
    final abis = rawAbis is List
        ? rawAbis.map((Object? item) => item?.toString() ?? '').where((String s) => s.isNotEmpty).toList()
        : const <String>[];

    return NativeDeviceInfo(
      bridgeConnected: map['bridgeConnected'] == true,
      platform: map['platform']?.toString() ?? 'unknown',
      manufacturer: map['manufacturer']?.toString() ?? 'unknown',
      model: map['model']?.toString() ?? 'unknown',
      brand: map['brand']?.toString() ?? 'unknown',
      device: map['device']?.toString() ?? 'unknown',
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
      release: map['release']?.toString() ?? 'unknown',
      packageName: map['packageName']?.toString() ?? 'unknown',
      supportedAbis: abis,
      minSdk: (map['minSdk'] as num?)?.toInt() ?? 0,
      targetSdk: (map['targetSdk'] as num?)?.toInt() ?? 0,
      methodChannel: map['methodChannel']?.toString() ?? '',
      eventChannel: map['eventChannel']?.toString() ?? '',
      freeStorageBytes: (map['freeStorageBytes'] as num?)?.toInt() ?? 0,
      externalFilesDir: map['externalFilesDir']?.toString() ?? '',
    );
  }

  /// Whether the Kotlin side acknowledged the bridge call.
  final bool bridgeConnected;

  /// Host platform identifier (expected `android`).
  final String platform;

  /// Hardware manufacturer (`Build.MANUFACTURER`).
  final String manufacturer;

  /// Device model name (`Build.MODEL`).
  final String model;

  /// Device brand (`Build.BRAND`).
  final String brand;

  /// Industrial design code name (`Build.DEVICE`).
  final String device;

  /// Android API level (`Build.VERSION.SDK_INT`).
  final int sdkInt;

  /// Android release string (`Build.VERSION.RELEASE`).
  final String release;

  /// Native Android application package name.
  final String packageName;

  /// Supported CPU ABIs on the device.
  final List<String> supportedAbis;

  /// Configured minimum SDK version reported by `ApplicationInfo`.
  final int minSdk;

  /// Configured target SDK version reported by `ApplicationInfo`.
  final int targetSdk;

  /// Available free internal storage bytes from Android `StatFs`.
  final int freeStorageBytes;

  /// App-specific external files directory path on Android.
  final String externalFilesDir;

  /// MethodChannel identifier echoed from native code.
  final String methodChannel;

  /// EventChannel identifier echoed from native code.
  final String eventChannel;

  /// Readable hardware label combining manufacturer and model.
  String get displayModel => '$manufacturer $model'.trim();
}
