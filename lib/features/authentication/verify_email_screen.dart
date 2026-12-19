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

/// 10._verify_email and 11._verify_email_error.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _codeCtrl = TextEditingController();
  String? _errorMessage;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  void _verify() {
    final code = _codeCtrl.text.trim();
    if (code.length != 6 || code == '000000') {
      setState(() => _errorMessage = "That code didn't match. Try again.");
      return;
    }

    final state = Get.find<TestPilotStateService>();
    state.isLoggedIn.value = true;
    state.isGuestMode.value = false;
    setState(() => _errorMessage = null);
    Get.offAllNamed<void>(AppRoutes.permissions);
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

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
            Obx(
              () => Text(
                'We sent a 6-digit code to ${state.userEmail.value}.',
                style: AppTypography.bodyLg.copyWith(
                  color: AppColors.textSecondary,
                ),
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
                  onPressed: () {
                    setState(() => _errorMessage = null);
                    Get.snackbar(
                      'Code resent',
                      'A new verification code was sent.',
                      snackPosition: SnackPosition.BOTTOM,
                    );
                  },
                  child: Text(
                    'Resend code',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.yellow500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            TpPrimaryButton(label: 'Verify', onPressed: _verify),
          ],
        ),
      ),
    );
  }
}
