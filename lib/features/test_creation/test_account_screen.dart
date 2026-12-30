import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 24._test_account — Configure encrypted on-device test account credentials.
class TestAccountScreen extends StatefulWidget {
  const TestAccountScreen({super.key});

  @override
  State<TestAccountScreen> createState() => _TestAccountScreenState();
}

class _TestAccountScreenState extends State<TestAccountScreen> {
  late final TextEditingController _emailCtrl;
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _phonePinCtrl;
  bool _showMoreFields = false;
  bool _tryWrongLogins = true;

  @override
  void initState() {
    super.initState();
    final acct = Get.find<TestPilotStateService>().testAccount.value;
    _emailCtrl = TextEditingController(text: acct.emailOrUsername);
    _passwordCtrl = TextEditingController(text: acct.password);
    _phonePinCtrl = TextEditingController(text: acct.phoneOrPin);
    _tryWrongLogins = acct.tryWrongLogins;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phonePinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: 'Test account',
      bottomBar: TpBottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TpPrimaryButton(
              label: 'Save account',
              onPressed: () {
                state.testAccount.value = TestAccountConfig(
                  emailOrUsername: _emailCtrl.text.trim(),
                  password: _passwordCtrl.text,
                  phoneOrPin: _phonePinCtrl.text.trim(),
                  tryWrongLogins: _tryWrongLogins,
                );
                Get.back<void>();
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TpDangerButton(
              label: 'Remove account',
              onPressed: () {
                state.testAccount.value = const TestAccountConfig();
                Get.back<void>();
              },
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          const TpPrivacyNote(
            message:
                'Use a test account, not your personal one. TestPilot does not upload it, and hides it in report text. Screenshots and videos can still show it.',
          ),
          const SizedBox(height: AppSpacing.lg),
          TpTextField(
            controller: _emailCtrl,
            label: 'Email or username',
            hintText: 'test@buggyshop.in',
          ),
          const SizedBox(height: AppSpacing.md),
          TpTextField(
            controller: _passwordCtrl,
            label: 'Password',
            hintText: 'Enter test password',
            isPassword: true,
          ),
          const SizedBox(height: AppSpacing.md),
          InkWell(
            onTap: () => setState(() => _showMoreFields = !_showMoreFields),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                children: <Widget>[
                  Icon(
                    _showMoreFields ? Icons.expand_less : Icons.expand_more,
                    color: AppColors.yellow500,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'More fields (Phone number, PIN)',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.yellow500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_showMoreFields) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            TpTextField(
              controller: _phonePinCtrl,
              label: 'Phone number or PIN',
              hintText: '+91 9876543210 / 1234',
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          TpCard(
            child: SwitchListTile(
              value: _tryWrongLogins,
              onChanged: (bool v) => setState(() => _tryWrongLogins = v),
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Also try wrong logins',
                style: AppTypography.labelLg,
              ),
              subtitle: Text(
                'Tests wrong password and empty fields once, then logs in normally.',
                style: AppTypography.caption,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
              border: Border.all(color: AppColors.outline),
            ),
            child: Text(
              'If the app asks for a code (OTP), TestPilot will pause and ask you to type the code. It never guesses codes.',
              style: AppTypography.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
