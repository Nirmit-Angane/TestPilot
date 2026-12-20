import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/routes/app_routes.dart';
import '../../core/config/env.dart';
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

/// 06._sign_up and 07._sign_up_error.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, this.initialError});

  final String? initialError;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen>
    with WidgetsBindingObserver {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _agreedToTerms = false;
  bool _isLoading = false;
  bool _socialLoading = false;
  bool _emailTakenError = false;
  bool _smtpFailureError = false;
  String? _errorBanner;
  Map<String, String> _fieldErrors = const <String, String>{};

  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _errorBanner = widget.initialError;
    _termsTap = TapGestureRecognizer()
      ..onTap = () => _openLegalUrl(Env.termsUrl);
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => _openLegalUrl(Env.privacyUrl);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final auth = Get.find<AuthService>();
      if (auth.hasPendingGithubSignIn && _socialLoading) {
        // If user returned from browser without triggering deep link, treat as cancelled (§9).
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
    _termsTap.dispose();
    _privacyTap.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  bool get _has8Chars => _passwordCtrl.text.length >= 8;
  bool get _hasNumber => RegExp(r'\d').hasMatch(_passwordCtrl.text);
  bool get _hasLetter => RegExp(r'[A-Za-z]').hasMatch(_passwordCtrl.text);

  Future<void> _openLegalUrl(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim().toLowerCase();

    final localErrors = <String, String>{};
    if (name.isEmpty || name.length > 80) {
      localErrors['name'] = 'Enter your full name (1–80 characters).';
    }
    if (!email.contains('@') || !email.contains('.')) {
      localErrors['email'] = 'Enter a valid email address.';
    }
    if (!(_has8Chars && _hasNumber && _hasLetter)) {
      localErrors['password'] = 'Password must meet all three rules below.';
    }
    if (localErrors.isNotEmpty) {
      setState(() {
        _fieldErrors = localErrors;
        _errorBanner = null;
        _emailTakenError = false;
        _smtpFailureError = false;
      });
      return;
    }
    if (!_agreedToTerms) {
      setState(() {
        _fieldErrors = const <String, String>{};
        _errorBanner = 'Please agree to the Terms and Privacy policy.';
        _emailTakenError = false;
        _smtpFailureError = false;
      });
      return;
    }

    setState(() {
      _errorBanner = null;
      _fieldErrors = const <String, String>{};
      _emailTakenError = false;
      _smtpFailureError = false;
      _isLoading = true;
    });

    final auth = Get.find<AuthService>();
    final state = Get.find<TestPilotStateService>();
    try {
      final res = await auth.signup(
        name: name,
        email: email,
        password: _passwordCtrl.text,
        acceptedTerms: _agreedToTerms,
      );
      if (!mounted) return;
      state.userName.value = name;
      state.userEmail.value = res.email;
      setState(() => _isLoading = false);
      Get.toNamed<void>(
        AppRoutes.verifyEmail,
        arguments: <String, dynamic>{
          'email': res.email,
          'resendCooldown': res.resendAvailableInSec,
        },
      );
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _fieldErrors = e.fields;
        _emailTakenError = e.code == 'EMAIL_TAKEN';
        // §4.1 gotcha: on 500 from signup, account row already exists; offer Resend / Log in.
        _smtpFailureError = e.code == 'INTERNAL' || e.status == 500;
        if (_smtpFailureError) {
          _errorBanner =
              "Couldn't send the verification email. Your account may already be created.";
        } else if (e.code == 'VALIDATION_ERROR') {
          _errorBanner = e.fields['acceptedTerms'] ??
              e.fields['_'] ??
              'Please check the highlighted fields.';
        } else {
          _errorBanner = e.userFriendlyMessage();
        }
      });
    }
  }

  Future<void> _signInGoogle() async {
    setState(() {
      _errorBanner = null;
      _socialLoading = true;
    });
    try {
      final user = await Get.find<AuthService>().signInWithGoogle();
      if (!mounted) return;
      setState(() => _socialLoading = false);
      if (user != null) {
        Get.offAllNamed<void>(AppRoutes.permissions);
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _socialLoading = false;
        _errorBanner = e.userFriendlyMessage();
      });
    }
  }

  Future<void> _signInGitHub() async {
    setState(() {
      _errorBanner = null;
      _socialLoading = true;
    });
    try {
      await Get.find<AuthService>().startGitHubSignIn();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _socialLoading = false;
        _errorBanner = e.userFriendlyMessage();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isLoading || _socialLoading;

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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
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
                      ],
                    ),
                    if (_emailTakenError || _smtpFailureError) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: <Widget>[
                          if (_smtpFailureError)
                            TextButton(
                              onPressed: () {
                                final email =
                                    _emailCtrl.text.trim().toLowerCase();
                                Get.toNamed<void>(
                                  AppRoutes.verifyEmail,
                                  arguments: <String, dynamic>{
                                    'email': email,
                                    'resendCooldown': 0,
                                  },
                                );
                              },
                              child: const Text('Resend code'),
                            ),
                          TextButton(
                            onPressed: () => Get.offNamed<void>(
                              AppRoutes.login,
                              arguments: <String, dynamic>{
                                'email': _emailCtrl.text.trim().toLowerCase(),
                              },
                            ),
                            child: const Text('Log in instead'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            TpTextField(
              controller: _nameCtrl,
              label: 'Full name',
              hintText: 'Riya Sharma',
              errorText: _fieldErrors['name'],
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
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
              hintText: 'Create a password',
              errorText: _fieldErrors['password'],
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
              title: RichText(
                text: TextSpan(
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.textPrimary,
                  ),
                  children: <InlineSpan>[
                    const TextSpan(text: 'I agree to the '),
                    TextSpan(
                      text: 'Terms',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.yellow500,
                        decoration: TextDecoration.underline,
                      ),
                      recognizer: _termsTap,
                    ),
                    const TextSpan(text: ' and '),
                    TextSpan(
                      text: 'Privacy policy',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.yellow500,
                        decoration: TextDecoration.underline,
                      ),
                      recognizer: _privacyTap,
                    ),
                  ],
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
              onPressed: busy ? null : _submit,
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
