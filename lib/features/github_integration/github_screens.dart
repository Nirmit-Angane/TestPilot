import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 50._connect_github — Fine-grained PAT setup for GitHub issue filing.
class ConnectGithubScreen extends StatefulWidget {
  const ConnectGithubScreen({super.key});

  @override
  State<ConnectGithubScreen> createState() => _ConnectGithubScreenState();
}

class _ConnectGithubScreenState extends State<ConnectGithubScreen> {
  final _tokenCtrl = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      setState(() => _tokenCtrl.text = data!.text!.trim());
    }
  }

  void _connect() {
    final token = _tokenCtrl.text.trim();
    if (token.length < 10) {
      setState(
        () => _errorText = 'Paste a valid GitHub fine-grained personal access token.',
      );
      return;
    }
    final state = Get.find<TestPilotStateService>();
    state.githubConnected.value = true;
    Get.offNamed<void>(AppRoutes.githubConnected);
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'GitHub',
      bottomBar: TpBottomActionBar(
        child: TpPrimaryButton(label: 'Connect', onPressed: _connect),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          Text('Send bugs to GitHub', style: AppTypography.titleLg),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'TestPilot files issues with the video, steps and crash log. Nothing is sent unless you tap File on GitHub.',
            style: AppTypography.bodyMd,
          ),
          const SizedBox(height: AppSpacing.lg),
          const _StepCard(step: '1', text: 'Create a fine-grained token'),
          const SizedBox(height: AppSpacing.sm),
          const _StepCard(step: '2', text: 'Give it Issues: Read and write'),
          const SizedBox(height: AppSpacing.sm),
          const _StepCard(step: '3', text: 'Paste it below'),
          const SizedBox(height: AppSpacing.md),
          TpSecondaryButton(
            label: 'Open GitHub token page',
            icon: Icons.open_in_new,
            onPressed: () {
              Get.snackbar(
                'GitHub token URL',
                'Open github.com/settings/personal-access-tokens in your browser.',
                snackPosition: SnackPosition.BOTTOM,
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          TpTextField(
            controller: _tokenCtrl,
            label: 'Personal access token',
            hintText: 'github_pat_...',
            isPassword: true,
            errorText: _errorText,
            suffixWidget: TextButton(
              onPressed: _paste,
              child: Text(
                'Paste',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.yellow500,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const TpPrivacyNote(
            message: 'The token is encrypted on this phone.',
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.step, required this.text});

  final String step;
  final String text;

  @override
  Widget build(BuildContext context) {
    return TpCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Text(
            step,
            style: AppTypography.monoMd.copyWith(
              color: AppColors.yellow500,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              text,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 51._github_connected — Connected GitHub account & default repositories.
class GithubConnectedScreen extends StatelessWidget {
  const GithubConnectedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: 'GitHub',
      bottomBar: TpBottomActionBar(
        child: TpDangerButton(
          label: 'Disconnect GitHub',
          onPressed: () {
            state.githubConnected.value = false;
            Get.offNamed<void>(AppRoutes.connectGithub);
          },
        ),
      ),
      body: Obx(
        () => ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            TpCard(
              child: Row(
                children: <Widget>[
                  const CircleAvatar(
                    backgroundColor: AppColors.surface3,
                    child: Icon(Icons.code, color: AppColors.yellow500),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '@${state.githubUsername.value}',
                          style: AppTypography.titleSm,
                        ),
                        const SizedBox(height: 2),
                        const TpStatusBadge(
                          label: 'Connected • Active',
                          color: AppColors.success,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Default repositories', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            ...state.githubRepos.map((String repo) {
              final appName = repo.contains('buggyshop') ? 'BuggyShop' : 'FitPulse';
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: TpCard(
                  onTap: () {
                    state.selectedGithubRepo.value = repo;
                    Get.snackbar(
                      'Default repository',
                      'Selected $repo',
                      snackPosition: SnackPosition.BOTTOM,
                    );
                  },
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(appName, style: AppTypography.labelLg),
                            Text(repo, style: AppTypography.monoSm),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
