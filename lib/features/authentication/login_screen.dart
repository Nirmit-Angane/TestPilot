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

/// 08._log_in and 09._log_in_error.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with WidgetsBindingObserver {
  late final TextEditingController _emailCtrl;
  final _passwordCtrl = TextEditingController();
  bool _isLoading = false;
  bool _socialLoading = false;
  bool _returnToHome = false;
  String? _errorText;
  String? _infoBanner;
  Map<String, String> _fieldErrors = const <String, String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final args = Get.arguments as Map<String, dynamic>?;
    _emailCtrl = TextEditingController(
      text: (args?['email'] as String?) ?? '',
    );
    _returnToHome = (args?['returnToHome'] as bool?) ?? false;
    if (Get.isRegistered<AuthService>()) {
      _infoBanner =
          (args?['banner'] as String?) ??
          Get.find<AuthService>().authBannerMessage.value;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final auth = Get.find<AuthService>();
      if (auth.hasPendingGithubSignIn && _socialLoading) {
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          if (mounted && _socialLoading && auth.hasPendingGithubSignIn) {
            auth.clearPendingGithubSignIn();
            setState(() => _socialLoading = false);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _navigateAfterLogin() {
    if (_returnToHome) {
      Get.offAllNamed<void>(AppRoutes.home);
    } else {
      Get.offAllNamed<void>(AppRoutes.permissions);
    }
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    final pass = _passwordCtrl.text;

    final localErrors = <String, String>{};
    if (!email.contains('@')) {
      localErrors['email'] = 'Enter a valid email address.';
    }
    if (pass.isEmpty) {
      localErrors['password'] = 'Enter your password.';
    }
    if (localErrors.isNotEmpty) {
      setState(() {
        _fieldErrors = localErrors;
        _errorText = null;
      });
      return;
    }

    setState(() {
      _errorText = null;
      _infoBanner = null;
      _fieldErrors = const <String, String>{};
      _isLoading = true;
    });

    final state = Get.find<TestPilotStateService>();
    final auth = Get.find<AuthService>();
    try {
      await auth.login(
        email: email,
        password: pass,
        keepLoggedIn: state.keepLoggedIn.value,
      );
      if (!mounted) return;
      setState(() => _isLoading = false);
      _navigateAfterLogin();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      if (e.code == 'EMAIL_NOT_VERIFIED') {
        Get.toNamed<void>(
          AppRoutes.verifyEmail,
          arguments: <String, dynamic>{
            'email': email,
            'resendCooldown': 60,
            'notice': 'Verify your email first. We sent a new code.',
          },
        );
        return;
      }
      setState(() {
        _fieldErrors = e.fields;
        if (e.code == 'INVALID_CREDENTIALS') {
          _errorText =
              'Email or password is wrong. Signed up with Google/GitHub? Use that button.';
        } else if (e.code == 'VALIDATION_ERROR') {
          _errorText = e.fields['_'];
        } else {
          _errorText = e.userFriendlyMessage();
        }
      });
    }
  }

  Future<void> _signInGoogle() async {
    setState(() {
      _errorText = null;
      _infoBanner = null;
      _socialLoading = true;
    });
    try {
      final user = await Get.find<AuthService>().signInWithGoogle();
      if (!mounted) return;
      setState(() => _socialLoading = false);
      if (user != null) {
        _navigateAfterLogin();
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _socialLoading = false;
        _errorText = e.userFriendlyMessage();
      });
    }
  }

  Future<void> _signInGitHub() async {
    setState(() {
      _errorText = null;
      _infoBanner = null;
      _socialLoading = true;
    });
    try {
      await Get.find<AuthService>().startGitHubSignIn();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _socialLoading = false;
        _errorText = e.userFriendlyMessage();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();
    final busy = _isLoading || _socialLoading;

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
            if (_infoBanner != null) ...<Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.yellow500.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                  border: Border.all(
                    color: AppColors.yellow500.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  _infoBanner!,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.yellow500,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            TpSecondaryButton(
              label: 'Continue with GitHub',
              icon: Icons.code,
              onPressed: busy ? null : _signInGitHub,
            ),
            const SizedBox(height: AppSpacing.sm),
            TpSecondaryButton(
              label: 'Continue with Google',
              icon: Icons.account_circle_outlined,
              onPressed: busy ? null : _signInGoogle,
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
                    Expanded(
                      child: Text(
                        _errorText!,
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.sevCritical,
                        ),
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
              errorText: _fieldErrors['email'],
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            TpTextField(
              controller: _passwordCtrl,
              label: 'Password',
              hintText: 'Enter password',
              errorText: _fieldErrors['password'],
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
              onPressed: busy ? null : _submit,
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
                onPressed: () async {
                  // Local flag only — zero network calls (§3, §15.6).
                  if (Get.isRegistered<AuthService>()) {
                    await Get.find<AuthService>()
                        .setContinueWithoutAccount(true);
                  } else {
                    state.isGuestMode.value = true;
                    state.isLoggedIn.value = false;
                  }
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
