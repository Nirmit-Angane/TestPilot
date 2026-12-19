import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 08._log_in and 09._log_in_error.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController(text: 'riya@mail.com');
  final _passwordCtrl = TextEditingController();
  bool _isLoading = false;
  String? _errorText;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passwordCtrl.text;
    if (!email.contains('@') || pass.isEmpty) {
      setState(() => _errorText = 'Wrong email or password');
      return;
    }
    if (pass == 'wrong') {
      setState(() => _errorText = 'Wrong email or password');
      return;
    }

    setState(() {
      _errorText = null;
      _isLoading = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;

    final state = Get.find<TestPilotStateService>();
    state.userEmail.value = email;
    state.isLoggedIn.value = true;
    state.isGuestMode.value = false;
    setState(() => _isLoading = false);
    Get.offAllNamed<void>(AppRoutes.permissions);
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: 'Welcome back',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Log in to keep your settings and GitHub connection.',
              style: AppTypography.bodyMd,
            ),
            const SizedBox(height: AppSpacing.lg),
            TpSecondaryButton(
              label: 'Continue with GitHub',
              icon: Icons.code,
              onPressed: () {
                Get.snackbar(
                  'GitHub sign-in',
                  'Configure OAuth backend to enable GitHub login.',
                  snackPosition: SnackPosition.BOTTOM,
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TpSecondaryButton(
              label: 'Continue with Google',
              icon: Icons.account_circle_outlined,
              onPressed: () {
                Get.snackbar(
                  'Google sign-in',
                  'Configure OAuth backend to enable Google login.',
                  snackPosition: SnackPosition.BOTTOM,
                );
              },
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
            if (_errorText != null) ...<Widget>[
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
                    Text(
                      _errorText!,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.sevCritical,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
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
              hintText: 'Enter password',
              isPassword: true,
              onSubmitted: (_) => _submit(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Get.toNamed<void>(AppRoutes.forgotPassword),
                child: Text(
                  'Forgot password?',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.yellow500,
                  ),
                ),
              ),
            ),
            Obx(
              () => CheckboxListTile(
                value: state.keepLoggedIn.value,
                onChanged: (bool? v) => state.keepLoggedIn.value = v ?? true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.yellow500,
                checkColor: AppColors.textOnYellow,
                title: Text(
                  'Keep me logged in on this phone',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TpPrimaryButton(
              label: 'Log in',
              isLoading: _isLoading,
              onPressed: _submit,
            ),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: TextButton(
                onPressed: () => Get.offNamed<void>(AppRoutes.signUp),
                child: Text(
                  'New to TestPilot? Create account',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.yellow500,
                  ),
                ),
              ),
            ),
            Center(
              child: TextButton(
                onPressed: () {
                  state.isGuestMode.value = true;
                  state.isLoggedIn.value = false;
                  Get.offAllNamed<void>(AppRoutes.permissions);
                },
                child: Text(
                  'Continue without an account',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textSecondary,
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
