import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/network/api_error.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 10._verify_email and 11._verify_email_error.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _codeCtrl = TextEditingController();
  String? _errorMessage;
  String? _infoBanner;
  bool _isLoading = false;
  bool _isResending = false;

  late String _email;
  int _cooldownSec = 60;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments as Map<String, dynamic>?;
    final state = Get.find<TestPilotStateService>();
    _email = (args?['email'] as String?) ?? state.userEmail.value;
    _infoBanner = args?['notice'] as String?;
    final initialCooldown = (args?['resendCooldown'] as int?) ?? 60;
    _startCountdown(initialCooldown);
  }

  void _startCountdown(int seconds) {
    _countdownTimer?.cancel();
    setState(() => _cooldownSec = seconds.clamp(0, 300));
    if (_cooldownSec <= 0) return;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldownSec <= 1) {
        t.cancel();
        setState(() => _cooldownSec = 0);
      } else {
        setState(() => _cooldownSec -= 1);
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _codeCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _errorMessage = 'Enter the 6-digit code from your email.');
      return;
    }

    setState(() {
      _errorMessage = null;
      _isLoading = true;
    });

    try {
      await Get.find<AuthService>().verifyEmail(email: _email, code: code);
      if (!mounted) return;
      setState(() => _isLoading = false);
      Get.offAllNamed<void>(AppRoutes.permissions);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (e.code == 'CODE_EXPIRED') {
          _cooldownSec = 0;
          _countdownTimer?.cancel();
          _errorMessage = e.message.isNotEmpty
              ? e.message
              : 'This code expired or had too many attempts. Request a new one.';
        } else if (e.code == 'VALIDATION_ERROR') {
          _errorMessage =
              e.fields['code'] ?? e.fields['email'] ?? e.userFriendlyMessage();
        } else {
          _errorMessage = e.userFriendlyMessage();
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Verification failed: $e';
      });
    }
  }

  Future<void> _resend() async {
    if (_cooldownSec > 0 || _isResending) return;
    setState(() {
      _isResending = true;
      _errorMessage = null;
    });
    try {
      final sec = await Get.find<AuthService>().resendCode(email: _email);
      if (!mounted) return;
      setState(() {
        _isResending = false;
        _infoBanner = 'We sent a fresh 6-digit code to $_email.';
      });
      _startCountdown(sec);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _isResending = false;
        _errorMessage = e.userFriendlyMessage();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isResending = false;
        _errorMessage = 'Resend failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.surface2,
                borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                border: Border.all(color: AppColors.outline),
              ),
              child: const Icon(
                Icons.mail_outline,
                color: AppColors.yellow500,
                size: 26,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Check your email', style: AppTypography.titleLg),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'We sent a 6-digit code to $_email.',
              style: AppTypography.bodyLg.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Get.back<void>(),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(
                'Change email',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.yellow500,
                ),
              ),
            ),
            if (_infoBanner != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.yellow500.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                  border: Border.all(
                    color: AppColors.yellow500.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  _infoBanner!,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.yellow500,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            TpTextField(
              controller: _codeCtrl,
              label: '6-digit verification code',
              hintText: '123456',
              keyboardType: TextInputType.number,
              errorText: _errorMessage,
              onSubmitted: (_) => _verify(),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Text("Didn't get it? ", style: AppTypography.bodyMd),
                TextButton(
                  onPressed:
                      (_cooldownSec > 0 || _isResending) ? null : _resend,
                  child: Text(
                    _cooldownSec > 0
                        ? 'Resend in ${_cooldownSec}s'
                        : (_isResending ? 'Sending…' : 'Resend code'),
                    style: AppTypography.labelMd.copyWith(
                      color: (_cooldownSec > 0 || _isResending)
                          ? AppColors.textTertiary
                          : AppColors.yellow500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            TpPrimaryButton(
              label: 'Verify',
              isLoading: _isLoading,
              onPressed: _isLoading ? null : _verify,
            ),
          ],
        ),
      ),
    );
  }
}
