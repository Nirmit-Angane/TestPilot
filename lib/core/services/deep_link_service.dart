import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../config/env.dart';
import '../network/api_error.dart';
import 'auth_service.dart';

/// Listens for `testpilot://` deep links on cold start and while running (§12).
///
/// Supported links:
/// - `testpilot://reset?token=<token>` -> opens Set New Password screen
/// - `testpilot://auth/github?code=<code>` -> exchanges code for session
class DeepLinkService extends GetxService {
  DeepLinkService({required this.authService});

  final AuthService authService;

  StreamSubscription<Uri>? _sub;
  Uri? _lastHandledUri;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final appLinks = AppLinks();
      final initial = await appLinks.getInitialLink();
      if (initial != null) {
        unawaited(handleUri(initial));
      }
      _sub = appLinks.uriLinkStream.listen(
        (Uri uri) => unawaited(handleUri(uri)),
        onError: (_) {},
      );
    } on MissingPluginException {
      // Ignore in unit/widget tests where app_links isn't registered.
    } on PlatformException {
      // Ignore on unsupported platforms.
    }
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }

  /// Processes an incoming URI (`testpilot://reset?...` or `testpilot://auth/github?...`).
  Future<void> handleUri(Uri uri) async {
    if (uri.scheme != Env.appScheme) return;
    if (_lastHandledUri == uri) return;
    _lastHandledUri = uri;

    // 1. Password reset link: testpilot://reset?token=...
    if (uri.host == 'reset') {
      final token = uri.queryParameters['token'];
      if (token != null && token.isNotEmpty) {
        Get.toNamed<void>(
          AppRoutes.setNewPassword,
          arguments: <String, dynamic>{'token': token},
        );
      }
      return;
    }

    // 2. GitHub OAuth callback: testpilot://auth/github?code=...
    if (uri.host == 'auth' && uri.path == '/github') {
      final code = uri.queryParameters['code'];
      if (code == null || code.isEmpty) return;
      try {
        final user = await authService.completeGitHubSignIn(code);
        if (user != null && Get.key.currentContext != null) {
          Get.offAllNamed<void>(AppRoutes.permissions);
        }
      } on ApiError catch (e) {
        if (Get.key.currentContext != null) {
          Get.snackbar(
            'GitHub sign-in failed',
            e.userFriendlyMessage(),
            snackPosition: SnackPosition.BOTTOM,
          );
        }
      }
    }
  }
}
