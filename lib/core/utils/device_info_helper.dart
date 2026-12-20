import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

/// Resolves a human-readable device name (`<manufacturer> <model>`, max 100 chars)
/// for session metadata and login alert emails (§13).
Future<String> resolveDeviceName() async {
  try {
    if (Platform.isAndroid) {
      final info = await DeviceInfoPlugin().androidInfo;
      final combined = '${info.manufacturer} ${info.model}'.trim();
      if (combined.isNotEmpty) {
        return combined.length > 100 ? combined.substring(0, 100) : combined;
      }
    }
  } catch (_) {
    // Fallback in unit tests or unsupported platforms.
  }
  return 'Unknown device';
}
