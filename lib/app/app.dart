import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import 'bindings/initial_binding.dart';
import 'routes/app_pages.dart';

/// Root GetX application widget for TestPilot.
class TestPilotApp extends StatelessWidget {
  const TestPilotApp({
    super.key,
    this.initialBinding,
    this.initialRoute,
  });

  /// Optional override for dependency injection in tests.
  final Bindings? initialBinding;

  /// Optional initial route override for tests.
  final String? initialRoute;

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.dark,
      initialBinding: initialBinding ?? InitialBinding(),
      initialRoute: initialRoute ?? AppPages.initial,
      getPages: AppPages.routes,
    );
  }
}
