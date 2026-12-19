import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 12._forgot_password — Request password reset link.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController(text: 'riya@mail.com');
  String? _errorText;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  void _sendResetLink() {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      setState(() => _errorText = 'Enter a valid account email.');
      return;
    }
    Get.find<TestPilotStateService>().pendingResetEmail.value = email;
    Get.toNamed<void>(AppRoutes.setNewPassword);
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
              onPressed: _sendResetLink,
            ),
          ],
        ),
      ),
    );
  }
}

/// 13._set_new_password — Enter and confirm a new password.
class SetNewPasswordScreen extends StatefulWidget {
  const SetNewPasswordScreen({super.key});

  @override
  State<SetNewPasswordScreen> createState() => _SetNewPasswordScreenState();
}

class _SetNewPasswordScreenState extends State<SetNewPasswordScreen> {
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  bool get _has8Chars => _passwordCtrl.text.length >= 8;
  bool get _hasNumber => RegExp(r'\d').hasMatch(_passwordCtrl.text);
  bool get _hasLetter => RegExp(r'[A-Za-z]').hasMatch(_passwordCtrl.text);

  void _save() {
    if (!(_has8Chars && _hasNumber && _hasLetter)) {
      setState(() => _errorText = 'Password must meet all three rules.');
      return;
    }
    if (_passwordCtrl.text != _confirmCtrl.text) {
      setState(() => _errorText = 'Passwords do not match.');
      return;
    }
    setState(() => _errorText = null);
    Get.offNamed<void>(AppRoutes.login);
    Get.snackbar(
      'Password updated',
      'You can now log in with your new password.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Set a new password',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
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
            const SizedBox(height: AppSpacing.xl),
            TpPrimaryButton(label: 'Save password', onPressed: _save),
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
