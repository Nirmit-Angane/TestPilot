import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/models/qa_models.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/tp_buttons.dart';
import '../../../shared/widgets/tp_cards.dart';
import '../../../shared/widgets/tp_inputs.dart';
import '../../../shared/widgets/tp_scaffold.dart';
import '../../apk_manager/controllers/apk_manager_controller.dart';
import '../controllers/test_configuration_controller.dart';

/// Module B — QA Test Configuration screen with safety guardrails.
class TestConfigurationScreen extends StatefulWidget {
  const TestConfigurationScreen({super.key});

  @override
  State<TestConfigurationScreen> createState() =>
      _TestConfigurationScreenState();
}

class _TestConfigurationScreenState extends State<TestConfigurationScreen> {
  late final TestConfigurationController _controller;
  late final TextEditingController _objectiveCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _extraCtrl;

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<TestConfigurationController>()) {
      Get.put<TestConfigurationController>(
        TestConfigurationController(storageService: Get.find<StorageService>()),
      );
    }
    _controller = Get.find<TestConfigurationController>();
    _objectiveCtrl = TextEditingController(text: _controller.objective.value);
    _usernameCtrl = TextEditingController(text: _controller.testUsername.value);
    _passwordCtrl = TextEditingController(text: _controller.testPassword.value);
    _extraCtrl = TextEditingController(
      text: _controller.additionalInstructions.value,
    );
  }

  @override
  void dispose() {
    _objectiveCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _extraCtrl.dispose();
    super.dispose();
  }

  Future<void> _onGeneratePlan() async {
    _controller.objective.value = _objectiveCtrl.text;
    _controller.testUsername.value = _usernameCtrl.text;
    _controller.testPassword.value = _passwordCtrl.text;
    _controller.additionalInstructions.value = _extraCtrl.text;

    if (!_controller.validateConfiguration()) return;
    await _controller.saveCredentialsSecurely();
    Get.toNamed<void>(AppRoutes.aiTestPlanPreview);
  }

  @override
  Widget build(BuildContext context) {
    final apk = Get.isRegistered<ApkManagerController>()
        ? Get.find<ApkManagerController>().selectedApk.value
        : null;

    return TpScaffold(
      showBack: true,
      title: 'Test configuration',
      bottomBar: TpBottomActionBar(
        child: TpPrimaryButton(
          label: 'Generate test plan',
          icon: Icons.auto_awesome_mosaic_outlined,
          onPressed: _onGeneratePlan,
        ),
      ),
      body: Obx(() {
        final error = _controller.validationError.value;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            TpCard(
              child: Row(
                children: <Widget>[
                  const Icon(Icons.android, color: AppColors.yellow500),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          apk?.appName ?? 'Target application',
                          style: AppTypography.titleSm,
                        ),
                        Text(
                          apk?.packageName ?? 'Select an APK or installed app',
                          style: AppTypography.monoSm,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TpTextField(
              controller: _objectiveCtrl,
              label: 'Testing objective',
              hintText:
                  'e.g. Test signup, login, product search, add to cart, and checkout.',
              maxLines: 4,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Testing depth', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: TestDepth.values.map((TestDepth d) {
                final selected = _controller.depth.value == d;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: d == TestDepth.deep ? 0 : AppSpacing.sm,
                    ),
                    child: ChoiceChip(
                      label: Text('${d.label} (${d.maxSteps})'),
                      selected: selected,
                      onSelected: (_) => _controller.depth.value = d,
                      selectedColor: AppColors.yellow500,
                      labelStyle: AppTypography.labelMd.copyWith(
                        color: selected
                            ? AppColors.textOnYellow
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Test categories', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: TestCategory.values.map((TestCategory c) {
                final selected = _controller.selectedCategories.contains(c);
                return FilterChip(
                  label: Text(c.label),
                  selected: selected,
                  onSelected: (_) => _controller.toggleCategory(c),
                  selectedColor: AppColors.yellow500.withValues(alpha: 0.2),
                  checkmarkColor: AppColors.yellow500,
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Optional test account', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpTextField(
              controller: _usernameCtrl,
              label: 'Test email or username',
              hintText: 'qa.user@example.com',
            ),
            const SizedBox(height: AppSpacing.sm),
            TpTextField(
              controller: _passwordCtrl,
              label: 'Test password (stored in Android Keystore)',
              hintText: 'Masked and never sent to external AI',
              isPassword: true,
            ),
            const SizedBox(height: AppSpacing.lg),
            TpTextField(
              controller: _extraCtrl,
              label: 'Additional testing instructions (optional)',
              hintText: 'Try invalid email addresses, empty inputs, and long text.',
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.lg),
            const TpPrivacyNote(
              message:
                  'Safety rules: TestPilot never automates real payments, transfers, OTP/CAPTCHA bypasses, or destructive actions. Passwords are masked and never sent to AI.',
            ),
            const SizedBox(height: AppSpacing.sm),
            CheckboxListTile(
              value: _controller.authorizedAppConfirmed.value,
              onChanged: (bool? v) =>
                  _controller.authorizedAppConfirmed.value = v ?? false,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.yellow500,
              checkColor: AppColors.textOnYellow,
              title: Text(
                'I own or am authorized to test this application.',
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.sevCritical.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                  border: Border.all(color: AppColors.sevCritical),
                ),
                child: Text(
                  error,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.sevCritical,
                  ),
                ),
              ),
            ],
          ],
        );
      }),
    );
  }
}
