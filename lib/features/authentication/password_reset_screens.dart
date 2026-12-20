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
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 12._forgot_password — Request password reset link.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  String? _errorText;
  bool _isLoading = false;
  bool _sent = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendResetLink() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    if (!email.contains('@')) {
      setState(() => _errorText = 'Enter a valid account email.');
      return;
    }

    setState(() {
      _errorText = null;
      _isLoading = true;
    });

    try {
      await Get.find<AuthService>().forgotPassword(email: email);
      if (!mounted) return;
      Get.find<TestPilotStateService>().pendingResetEmail.value = email;
      setState(() {
        _isLoading = false;
        _sent = true;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorText = e.fields['email'] ?? e.userFriendlyMessage();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Reset your password',
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              "Enter your account email. We'll send a reset link.",
              style: AppTypography.bodyMd,
            ),
            const SizedBox(height: AppSpacing.xl),
            if (_sent) ...<Widget>[
              TpCard(
                borderColor: AppColors.success.withValues(alpha: 0.45),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.mark_email_read_outlined,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text('Check your inbox', style: AppTypography.titleSm),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'If an account exists for ${_emailCtrl.text.trim().toLowerCase()}, we emailed a reset link. Tap the link on this phone to set a new password.',
                      style: AppTypography.bodyMd,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              TpSecondaryButton(
                label: 'Back to Log in',
                onPressed: () => Get.offNamed<void>(AppRoutes.login),
              ),
            ] else ...<Widget>[
              TpTextField(
                controller: _emailCtrl,
                label: 'Email',
                hintText: 'riya@mail.com',
                keyboardType: TextInputType.emailAddress,
                errorText: _errorText,
                onSubmitted: (_) => _sendResetLink(),
              ),
              const SizedBox(height: AppSpacing.xl),
              TpPrimaryButton(
                label: 'Send reset link',
                isLoading: _isLoading,
                onPressed: _isLoading ? null : _sendResetLink,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 13._set_new_password — Handles both deep-link password reset (`token`)
/// and authenticated password change (`POST /me/password`).
class SetNewPasswordScreen extends StatefulWidget {
  const SetNewPasswordScreen({super.key, this.resetToken});

  final String? resetToken;

  @override
  State<SetNewPasswordScreen> createState() => _SetNewPasswordScreenState();
}

class _SetNewPasswordScreenState extends State<SetNewPasswordScreen> {
  final _currentCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  String? _token;
  String? _currentError;
  String? _errorText;
  bool _isTokenProblem = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments as Map<String, dynamic>?;
    _token = widget.resetToken ?? (args?['token'] as String?);
  }

  bool get _isResetMode => _token != null && _token!.isNotEmpty;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  bool get _has8Chars => _passwordCtrl.text.length >= 8;
  bool get _hasNumber => RegExp(r'\d').hasMatch(_passwordCtrl.text);
  bool get _hasLetter => RegExp(r'[A-Za-z]').hasMatch(_passwordCtrl.text);

  Future<void> _save() async {
    if (!_isResetMode && _currentCtrl.text.isEmpty) {
      setState(() => _currentError = 'Enter your current password.');
      return;
    }
    if (!(_has8Chars && _hasNumber && _hasLetter)) {
      setState(() => _errorText = 'Password must meet all three rules.');
      return;
    }
    if (_passwordCtrl.text != _confirmCtrl.text) {
      setState(() => _errorText = 'Passwords do not match.');
      return;
    }

    setState(() {
      _currentError = null;
      _errorText = null;
      _isTokenProblem = false;
      _isLoading = true;
    });

    final auth = Get.find<AuthService>();
    try {
      if (_isResetMode) {
        await auth.resetPassword(
          token: _token!,
          newPassword: _passwordCtrl.text,
        );
        if (!mounted) return;
        setState(() => _isLoading = false);
        Get.offAllNamed<void>(
          AppRoutes.login,
          arguments: <String, dynamic>{
            'banner': 'Password updated. Log in with your new password.',
          },
        );
      } else {
        await auth.changePassword(
          currentPassword: _currentCtrl.text,
          newPassword: _passwordCtrl.text,
        );
        if (!mounted) return;
        setState(() => _isLoading = false);
        Get.back<void>();
        Get.snackbar(
          'Password updated',
          'Your other devices were logged out.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (e.code == 'RESET_TOKEN_INVALID' ||
            e.code == 'RESET_TOKEN_EXPIRED') {
          _isTokenProblem = true;
          _errorText = e.userFriendlyMessage();
        } else if (e.code == 'INVALID_CREDENTIALS') {
          _currentError = 'Current password is incorrect.';
        } else if (e.code == 'VALIDATION_ERROR') {
          _errorText =
              e.fields['newPassword'] ?? e.fields['token'] ?? e.userFriendlyMessage();
        } else {
          _errorText = e.userFriendlyMessage();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: _isResetMode ? 'Set a new password' : 'Change password',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (!_isResetMode) ...<Widget>[
              TpTextField(
                controller: _currentCtrl,
                label: 'Current password',
                hintText: 'Enter current password',
                isPassword: true,
                errorText: _currentError,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            TpTextField(
              controller: _passwordCtrl,
              label: 'New password',
              hintText: 'Enter new password',
              isPassword: true,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            _RuleCheck(met: _has8Chars, label: 'At least 8 characters'),
            const SizedBox(height: 6),
            _RuleCheck(met: _hasNumber, label: 'One number'),
            const SizedBox(height: 6),
            _RuleCheck(met: _hasLetter, label: 'One letter'),
            const SizedBox(height: AppSpacing.md),
            TpTextField(
              controller: _confirmCtrl,
              label: 'Confirm password',
              hintText: 'Re-enter new password',
              isPassword: true,
              errorText: _errorText,
              onSubmitted: (_) => _save(),
            ),
            if (_isTokenProblem) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.sevCritical.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                  border: Border.all(
                    color: AppColors.sevCritical.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _errorText ?? 'This reset link is no longer valid.',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.sevCritical,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextButton(
                      onPressed: () =>
                          Get.offNamed<void>(AppRoutes.forgotPassword),
                      child: const Text('Request a new link'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            TpPrimaryButton(
              label: 'Save password',
              isLoading: _isLoading,
              onPressed: _isLoading ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _RuleCheck extends StatelessWidget {
  const _RuleCheck({required this.met, required this.label});

  final bool met;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(
          met ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 16,
          color: met ? AppColors.success : AppColors.textTertiary,
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: AppTypography.caption.copyWith(
            color: met ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
