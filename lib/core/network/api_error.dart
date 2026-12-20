import 'package:dio/dio.dart';

/// Parsed error returned by the TestPilot backend or network layer.
class ApiError implements Exception {
  ApiError(
    this.status,
    this.code,
    this.message, {
    this.fields = const <String, String>{},
    this.retryAfterSec,
    this.requestId,
    this.rawData,
  });

  final int? status;

  /// `'NETWORK' | 'RATE_LIMITED' | 'UNKNOWN' | server error code`.
  final String code;
  final String message;
  final Map<String, String> fields;
  final int? retryAfterSec;
  final String? requestId;
  final dynamic rawData;

  bool get isNetwork => code == 'NETWORK';
  bool get isRateLimited => code == 'RATE_LIMITED' || status == 429;

  factory ApiError.fromDio(DioException e) {
    final res = e.response;
    final reqId = res?.headers.value('x-request-id');

    if (res == null) {
      return ApiError(
        null,
        'NETWORK',
        'No connection. Check your internet and try again.',
      );
    }

    final data = res.data;
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      final rawFields = err['fields'];
      final parsedFields = <String, String>{};
      if (rawFields is Map) {
        for (final entry in rawFields.entries) {
          parsedFields[entry.key.toString()] = entry.value.toString();
        }
      }
      final retryRaw = err['retryAfterSec'];
      final retryAfter = retryRaw is int
          ? retryRaw
          : int.tryParse(retryRaw?.toString() ?? '');
      return ApiError(
        res.statusCode,
        (err['code'] ?? 'UNKNOWN').toString(),
        (err['message'] ?? 'Something went wrong.').toString(),
        fields: parsedFields,
        retryAfterSec: retryAfter,
        requestId: reqId,
        rawData: data,
      );
    }

    // express-rate-limit returns plain text on 429 without a JSON error wrapper.
    if (res.statusCode == 429) {
      final ra = int.tryParse(res.headers.value('retry-after') ?? '');
      return ApiError(
        429,
        'RATE_LIMITED',
        'Too many tries. Wait a few minutes and try again.',
        retryAfterSec: ra,
        requestId: reqId,
        rawData: data,
      );
    }

    return ApiError(
      res.statusCode,
      'UNKNOWN',
      'Something went wrong. Try again.',
      requestId: reqId,
      rawData: data,
    );
  }

  /// User-facing copy mapped from backend error codes per Integration Guide §6.1.
  String userFriendlyMessage() {
    switch (code) {
      case 'NETWORK':
        return 'No connection. Check your internet and try again.';
      case 'RATE_LIMITED':
        if (retryAfterSec != null && retryAfterSec! >= 60) {
          final mins = (retryAfterSec! / 60).ceil();
          return 'Too many tries. Wait about $mins min and try again.';
        }
        return 'Too many tries. Wait a few minutes and try again.';
      case 'EMAIL_TAKEN':
        return 'This email already has an account.';
      case 'INVALID_CREDENTIALS':
        return 'Email or password is wrong. Try again or reset your password.';
      case 'EMAIL_NOT_VERIFIED':
        return 'Verify your email first. We sent a new code.';
      case 'CODE_INVALID':
        return 'That code is wrong. Check the email and try again.';
      case 'CODE_EXPIRED':
        return 'This code expired. Request a new one to continue.';
      case 'RESET_TOKEN_INVALID':
        return "This link isn't valid. Request a new one.";
      case 'RESET_TOKEN_EXPIRED':
        return 'This link expired. Request a new one.';
      case 'SESSION_REVOKED':
        return 'Your session expired. Log in again.';
      case 'SOCIAL_TOKEN_INVALID':
        if (status == null && message.isNotEmpty) {
          return message;
        }
        return status != null && message.isNotEmpty
            ? 'Sign-in failed (HTTP $status): $message'
            : 'Sign-in failed. Try again.';
      case 'REAUTH_REQUIRED':
        return 'Please sign in again to delete your account.';
      case 'SETTINGS_CONFLICT':
        return 'Settings were updated on another device.';
      case 'INTERNAL':
        return 'Something went wrong on our side. Try again.';
      default:
        return message;
    }
  }

  @override
  String toString() => 'ApiError($status, $code, $message)';
}
