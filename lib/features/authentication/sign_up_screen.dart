import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 06._sign_up and 07._sign_up_error.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, this.initialError});

  final String? initialError;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _agreedToTerms = true;
  bool _isLoading = false;
  String? _errorBanner;

  @override
  void initState() {
    super.initState();
    _errorBanner = widget.initialError;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  bool get _has8Chars => _passwordCtrl.text.length >= 8;
  bool get _hasNumber => RegExp(r'\d').hasMatch(_passwordCtrl.text);
  bool get _hasLetter => RegExp(r'[A-Za-z]').hasMatch(_passwordCtrl.text);

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _errorBanner = 'Enter your full name.');
      return;
    }
    if (!email.contains('@')) {
      setState(() => _errorBanner = 'Enter a valid email address.');
      return;
    }
    if (email.toLowerCase() == 'existing@mail.com') {
      setState(
        () => _errorBanner = 'An account with this email already exists.',
      );
      return;
    }
    if (!(_has8Chars && _hasNumber && _hasLetter)) {
      setState(
        () => _errorBanner = 'Password must meet all three rules below.',
      );
      return;
    }
    if (!_agreedToTerms) {
      setState(
        () => _errorBanner = 'Please agree to the Terms and Privacy policy.',
      );
      return;
    }

    setState(() {
      _errorBanner = null;
      _isLoading = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;

    final state = Get.find<TestPilotStateService>();
    state.userName.value = name;
    state.userEmail.value = email;
    setState(() => _isLoading = false);
    Get.toNamed<void>(AppRoutes.verifyEmail);
  }

  void _demoOAuth(String provider) {
    Get.snackbar(
      '$provider sign-in',
      'Local preview mode — configure OAuth backend to enable $provider sign-in.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Create your account',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Free for students and solo developers.',
              style: AppTypography.bodyMd,
            ),
            const SizedBox(height: AppSpacing.lg),
            TpSecondaryButton(
              label: 'Continue with GitHub',
              icon: Icons.code,
              onPressed: () => _demoOAuth('GitHub'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TpSecondaryButton(
              label: 'Continue with Google',
              icon: Icons.account_circle_outlined,
              onPressed: () => _demoOAuth('Google'),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: <Widget>[
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text('or use email', style: AppTypography.caption),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_errorBanner != null) ...<Widget>[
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
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.error_outline,
                      color: AppColors.sevCritical,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _errorBanner!,
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.sevCritical,
                        ),
                      ),
                    ),
                    if (_errorBanner!.contains('already exists'))
                      TextButton(
                        onPressed: () => Get.offNamed<void>(AppRoutes.login),
                        child: const Text('Log in instead'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            TpTextField(
              controller: _nameCtrl,
              label: 'Full name',
              hintText: 'Riya Sharma',
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            TpTextField(
              controller: _emailCtrl,
              label: 'Email',
              hintText: 'riya@mail.com',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            TpTextField(
              controller: _passwordCtrl,
              label: 'Password',
              hintText: 'Create a password',
              isPassword: true,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            _PasswordRuleRow(met: _has8Chars, label: 'At least 8 characters'),
            const SizedBox(height: 6),
            _PasswordRuleRow(met: _hasNumber, label: 'One number'),
            const SizedBox(height: 6),
            _PasswordRuleRow(met: _hasLetter, label: 'One letter'),
            const SizedBox(height: AppSpacing.md),
            CheckboxListTile(
              value: _agreedToTerms,
              onChanged: (bool? v) =>
                  setState(() => _agreedToTerms = v ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.yellow500,
              checkColor: AppColors.textOnYellow,
              title: Text(
                'I agree to the Terms and Privacy policy',
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const TpPrivacyNote(
              message:
                  'Your account stores only your name, email and settings. Tests stay on this phone.',
            ),
            const SizedBox(height: AppSpacing.lg),
            TpPrimaryButton(
              label: 'Create account',
              isLoading: _isLoading,
              onPressed: _submit,
            ),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: TextButton(
                onPressed: () => Get.offNamed<void>(AppRoutes.login),
                child: Text(
                  'Already have an account? Log in',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.yellow500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordRuleRow extends StatelessWidget {
  const _PasswordRuleRow({required this.met, required this.label});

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
