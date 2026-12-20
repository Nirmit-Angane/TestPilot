import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/routes/app_routes.dart';
import '../../core/models/backend_models.dart';
import '../../core/network/api_error.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/public_api_service.dart';
import '../../core/services/settings_sync_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';
import '../ai_planner/services/groq_ai_provider.dart';

/// 55._settings — Account, testing defaults, AI, GitHub, privacy, and about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();
    final auth = Get.isRegistered<AuthService>() ? Get.find<AuthService>() : null;
    final sync = Get.isRegistered<SettingsSyncService>()
        ? Get.find<SettingsSyncService>()
        : null;
    final publicApi = Get.isRegistered<PublicApiService>()
        ? Get.find<PublicApiService>()
        : null;

    return TpScaffold(
      title: 'Settings',
      bottomNavIndex: 2,
      body: Obx(() {
        final user = auth?.user.value;
        final isLoggedIn = user != null;
        final isOffline = auth?.isOffline.value ?? false;

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text('Account', style: AppTypography.titleSm),
                if (sync != null && isLoggedIn && sync.isSyncing.value)
                  Text('Syncing…', style: AppTypography.caption),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (isOffline && isLoggedIn) ...<Widget>[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  'Offline — account changes require an internet connection. Local tests always work.',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.warning,
                  ),
                ),
              ),
            ],
            if (isLoggedIn)
              _LoggedInAccountCard(
                user: user,
                auth: auth!,
                onRefreshMe: () async {
                  try {
                    await auth.fetchMe();
                    await sync?.pullSettings();
                  } on ApiError catch (e) {
                    Get.snackbar(
                      'Account',
                      e.userFriendlyMessage(),
                      snackPosition: SnackPosition.BOTTOM,
                    );
                  }
                },
                onEditProfile: () => _showEditProfileDialog(context, auth, user),
                onManageSessions: () => _showSessionsSheet(context, auth),
                onDeleteAccount: () =>
                    _showDeleteAccountDialog(context, auth, user),
              )
            else
              TpCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Using TestPilot without an account',
                      style: AppTypography.titleSm,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Your tests and reports stay on this phone. Sign in to sync settings across devices.',
                      style: AppTypography.bodyMd,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TpPrimaryButton(
                            label: 'Log in',
                            onPressed: () => Get.toNamed<void>(
                              AppRoutes.login,
                              arguments: const <String, dynamic>{
                                'returnToHome': true,
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TpSecondaryButton(
                            label: 'Create account',
                            onPressed: () => Get.toNamed<void>(AppRoutes.signUp),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.xl),
            Text('Testing', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: Column(
                children: <Widget>[
                  _SettingsTile(
                    label: 'Test defaults',
                    trailingText: '${state.stepBudget.value} steps',
                    onTap: () => Get.toNamed<void>(AppRoutes.newTest),
                  ),
                  _SettingsTile(
                    label: 'Test accounts',
                    trailingText: state.testAccount.value.isConfigured
                        ? 'Added'
                        : 'None',
                    onTap: () => Get.toNamed<void>(AppRoutes.testAccount),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('AI', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: Column(
                children: <Widget>[
                  _SettingsTile(
                    label: 'On-device AI model',
                    trailingText: state.aiModelReady.value
                        ? 'Model ready'
                        : 'Rules-only mode',
                    onTap: () => Get.toNamed<void>(AppRoutes.aiSetup),
                  ),
                  SwitchListTile(
                    value: state.preferCloudAi.value,
                    onChanged: (bool v) => state.setPreferCloudAi(v),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Use cloud-based AI',
                      style: AppTypography.bodyLg,
                    ),
                    subtitle: Text(
                      state.preferCloudAi.value
                          ? 'Cloud-based AI (GPT / Groq) runs first — faster on older phones.'
                          : 'On-device AI runs first, with cloud backup if slow or unavailable.',
                      style: AppTypography.caption,
                    ),
                  ),
                  SwitchListTile(
                    value: state.visionChecksEnabled.value,
                    onChanged: (bool v) => state.visionChecksEnabled.value = v,
                    contentPadding: EdgeInsets.zero,
                    title: Text('Vision checks', style: AppTypography.bodyLg),
                    subtitle: Text(
                      'Checks new screens for visual bugs. Uses more battery.',
                      style: AppTypography.caption,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Connections', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: _SettingsTile(
                label: 'GitHub',
                trailingText: state.githubConnected.value
                    ? 'Connected'
                    : 'Not connected',
                onTap: () => Get.toNamed<void>(
                  state.githubConnected.value
                      ? AppRoutes.githubConnected
                      : AppRoutes.connectGithub,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Privacy and storage', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    state.testRuns.isEmpty
                        ? 'No saved tests yet'
                        : 'Saved tests: ${state.testRuns.length}',
                    style: AppTypography.bodyMd,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _SettingsTile(
                    label: 'Auto-delete old tests',
                    trailingText: '${state.deleteTestsOlderThanDays.value} days',
                    onTap: () => _showRetentionDialog(context, state),
                  ),
                  _SettingsTile(
                    label: 'Delete all local test data',
                    textColor: AppColors.sevCritical,
                    onTap: () {
                      state.clearHistory();
                      Get.snackbar(
                        'Deleted',
                        'All local test history cleared.',
                        snackPosition: SnackPosition.BOTTOM,
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Diagnostics & Edge states', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              child: Column(
                children: <Widget>[
                  _SettingsTile(
                    label: 'Edge & error states gallery',
                    onTap: () => Get.toNamed<void>(AppRoutes.edgeStates),
                  ),
                  _SettingsTile(
                    label: 'Floating overlay states (31–35)',
                    onTap: () => Get.toNamed<void>(AppRoutes.overlayPreview),
                  ),
                  _SettingsTile(
                    label: 'Permissions setup',
                    onTap: () => Get.toNamed<void>(AppRoutes.permissions),
                  ),
                  _SettingsTile(
                    label: 'Cloud AI backup key (GPT / Groq)',
                    onTap: () => _showGroqKeyDialog(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            TpCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('About TestPilot 1.0.0', style: AppTypography.titleSm),
                  const SizedBox(height: 4),
                  Text(
                    'Made by SmoothOperator — Piyush Prajapat, Jayesh Chaudhary, Nirmit Angane',
                    style: AppTypography.bodyMd,
                  ),
                  if (publicApi != null) ...<Widget>[
                    const Divider(height: 20),
                    _SettingsTile(
                      label: 'Check for updates',
                      trailingText: publicApi.isUpdateAvailable.value
                          ? 'Update available'
                          : 'Up to date',
                      onTap: () => _checkForUpdate(context, publicApi),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _checkForUpdate(
    BuildContext context,
    PublicApiService publicApi,
  ) async {
    final info = await publicApi.checkForAppUpdate();
    if (!context.mounted) return;
    if (info == null) {
      Get.snackbar(
        'Update check',
        'Could not reach update server.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: AppColors.surface2,
        title: Text('TestPilot ${info.versionName}'),
        content: Text(
          publicApi.isUpdateAvailable.value
              ? '${info.notes ?? 'A newer version is available.'}\n\nBuild ${info.versionCode}'
              : 'You are on the latest version (${info.versionName}).',
          style: AppTypography.bodyMd,
        ),
        actions: <Widget>[
          if (info.apkUrl != null && info.apkUrl!.isNotEmpty)
            TextButton(
              onPressed: () {
                launchUrl(
                  Uri.parse(info.apkUrl!),
                  mode: LaunchMode.externalApplication,
                );
                Navigator.of(ctx).pop();
              },
              child: const Text('Download APK'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _showRetentionDialog(
    BuildContext context,
    TestPilotStateService state,
  ) async {
    const options = <int>[7, 30, 90, 365];
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        backgroundColor: AppColors.surface2,
        title: const Text('Delete tests older than'),
        children: options
            .map(
              (int days) => SimpleDialogOption(
                onPressed: () {
                  state.deleteTestsOlderThanDays.value = days;
                  Navigator.of(ctx).pop();
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text('$days days', style: AppTypography.bodyLg),
                    if (state.deleteTestsOlderThanDays.value == days)
                      const Icon(Icons.check, color: AppColors.yellow500),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Future<void> _showEditProfileDialog(
    BuildContext context,
    AuthService auth,
    AppUser user,
  ) async {
    final nameCtrl = TextEditingController(text: user.name);
    String? error;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setLocal) => AlertDialog(
          backgroundColor: AppColors.surface2,
          title: const Text('Edit profile'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Full name',
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final trimmed = nameCtrl.text.trim();
                      if (trimmed.isEmpty || trimmed.length > 80) {
                        setLocal(
                          () => error = 'Enter a name (1–80 characters).',
                        );
                        return;
                      }
                      setLocal(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await auth.updateName(trimmed);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } on ApiError catch (e) {
                        setLocal(() {
                          saving = false;
                          error = e.fields['name'] ?? e.userFriendlyMessage();
                        });
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
  }

  Future<void> _showSessionsSheet(
    BuildContext context,
    AuthService auth,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface2,
      isScrollControlled: true,
      builder: (BuildContext ctx) => _SessionsBottomSheet(auth: auth),
    );
  }

  Future<void> _showDeleteAccountDialog(
    BuildContext context,
    AuthService auth,
    AppUser user,
  ) async {
    final confirmCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String? error;
    bool deleting = false;
    bool needsReauth = false;

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setLocal) => AlertDialog(
          backgroundColor: AppColors.surface2,
          title: const Text('Delete account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'This permanently deletes your TestPilot account. Tests and reports on this phone stay untouched.',
                style: AppTypography.bodyMd,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: confirmCtrl,
                decoration: const InputDecoration(
                  labelText: 'Type DELETE to confirm',
                  hintText: 'DELETE',
                ),
              ),
              if (user.hasPassword) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Current password',
                  ),
                ),
              ],
              if (error != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  error!,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.sevCritical,
                  ),
                ),
              ],
              if (needsReauth) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: <Widget>[
                    if (user.identities.contains('google'))
                      OutlinedButton(
                        onPressed: () async {
                          try {
                            await auth.signInWithGoogle();
                            setLocal(() {
                              needsReauth = false;
                              error = 'Re-authenticated. Tap Delete now.';
                            });
                          } on ApiError catch (e) {
                            setLocal(() => error = e.userFriendlyMessage());
                          }
                        },
                        child: const Text('Re-auth Google'),
                      ),
                    if (user.identities.contains('github'))
                      OutlinedButton(
                        onPressed: () async {
                          try {
                            await auth.startGitHubSignIn();
                          } on ApiError catch (e) {
                            setLocal(() => error = e.userFriendlyMessage());
                          }
                        },
                        child: const Text('Re-auth GitHub'),
                      ),
                  ],
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: deleting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.sevCritical,
              ),
              onPressed: deleting
                  ? null
                  : () async {
                      if (confirmCtrl.text.trim() != 'DELETE') {
                        setLocal(() => error = 'Please type DELETE to confirm.');
                        return;
                      }
                      if (user.hasPassword && passCtrl.text.isEmpty) {
                        setLocal(() => error = 'Enter your password.');
                        return;
                      }
                      setLocal(() {
                        deleting = true;
                        error = null;
                      });
                      try {
                        await auth.deleteAccount(
                          password: user.hasPassword ? passCtrl.text : null,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        Get.offAllNamed<void>(AppRoutes.welcome);
                      } on ApiError catch (e) {
                        setLocal(() {
                          deleting = false;
                          needsReauth = e.code == 'REAUTH_REQUIRED';
                          error = e.fields['password'] ??
                              e.fields['confirm'] ??
                              e.userFriendlyMessage();
                        });
                      }
                    },
              child: Text(deleting ? 'Deleting…' : 'Delete account'),
            ),
          ],
        ),
      ),
    );
    confirmCtrl.dispose();
    passCtrl.dispose();
  }

  Future<void> _showGroqKeyDialog(BuildContext context) async {
    final storage = Get.isRegistered<StorageService>()
        ? Get.find<StorageService>()
        : null;
    final existing = await storage?.secureStorage.read(
      key: GroqAiProvider.secureStorageKey,
    );
    if (!context.mounted) return;
    final controller = TextEditingController(text: existing ?? '');

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surface2,
          title: const Text('Cloud AI Backup Key'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Stored in Android Keystore (flutter_secure_storage). Used seamlessly when the on-device model is unavailable, loses communication, or runs too slow. Accepts Groq (gsk_...) or OpenAI GPT (sk-...) keys.',
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                obscureText: true,
                decoration: const InputDecoration(
                  hintText: 'gsk_... or sk-...',
                  labelText: 'Cloud API Key',
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () async {
                await storage?.secureStorage.delete(
                  key: GroqAiProvider.secureStorageKey,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Clear'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final val = controller.text.trim();
                if (val.isNotEmpty) {
                  await storage?.secureStorage.write(
                    key: GroqAiProvider.secureStorageKey,
                    value: val,
                  );
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
  }
}

class _LoggedInAccountCard extends StatelessWidget {
  const _LoggedInAccountCard({
    required this.user,
    required this.auth,
    required this.onRefreshMe,
    required this.onEditProfile,
    required this.onManageSessions,
    required this.onDeleteAccount,
  });

  final AppUser user;
  final AuthService auth;
  final VoidCallback onRefreshMe;
  final VoidCallback onEditProfile;
  final VoidCallback onManageSessions;
  final VoidCallback onDeleteAccount;

  @override
  Widget build(BuildContext context) {
    final initials = user.name.trim().isNotEmpty
        ? user.name.trim().substring(0, user.name.trim().length >= 2 ? 2 : 1).toUpperCase()
        : 'TP';

    return TpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                backgroundColor: AppColors.yellow500,
                foregroundColor: AppColors.textOnYellow,
                child: Text(
                  initials,
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.textOnYellow,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(user.name, style: AppTypography.titleSm),
                    Text(user.email, style: AppTypography.caption),
                  ],
                ),
              ),
              TpStatusBadge(
                label: user.displayPlan,
                color: AppColors.textSecondary,
                showDot: false,
              ),
            ],
          ),
          if (user.identities.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              children: user.identities
                  .map(
                    (String id) => Chip(
                      label: Text(id, style: AppTypography.caption),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: AppColors.surface3,
                      side: BorderSide.none,
                    ),
                  )
                  .toList(),
            ),
          ],
          const Divider(height: 24),
          _SettingsTile(label: 'Edit profile', onTap: onEditProfile),
          if (user.hasPassword)
            _SettingsTile(
              label: 'Change password',
              onTap: () => Get.toNamed<void>(AppRoutes.setNewPassword),
            ),
          _SettingsTile(
            label: 'Active devices & sessions',
            onTap: onManageSessions,
          ),
          _SettingsTile(
            label: 'Sync account now',
            onTap: onRefreshMe,
          ),
          _SettingsTile(
            label: 'Log out',
            textColor: AppColors.sevHigh,
            onTap: () async {
              await auth.logout();
              Get.offAllNamed<void>(AppRoutes.welcome);
            },
          ),
          _SettingsTile(
            label: 'Delete account',
            textColor: AppColors.sevCritical,
            onTap: onDeleteAccount,
          ),
        ],
      ),
    );
  }
}

class _SessionsBottomSheet extends StatefulWidget {
  const _SessionsBottomSheet({required this.auth});

  final AuthService auth;

  @override
  State<_SessionsBottomSheet> createState() => _SessionsBottomSheetState();
}

class _SessionsBottomSheetState extends State<_SessionsBottomSheet> {
  List<UserSession> _sessions = const <UserSession>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.auth.fetchSessions();
      if (!mounted) return;
      setState(() {
        _sessions = list;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userFriendlyMessage();
        _loading = false;
      });
    }
  }

  Future<void> _revoke(UserSession session) async {
    try {
      await widget.auth.revokeSession(session.id);
      if (session.current) {
        await widget.auth.logout();
        if (mounted) Navigator.of(context).pop();
        Get.offAllNamed<void>(AppRoutes.welcome);
        return;
      }
      await _load();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.userFriendlyMessage());
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text('Active devices', style: AppTypography.titleMd),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text(
                  _error!,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.sevCritical,
                  ),
                ),
              )
            else if (_sessions.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text('No active sessions.', style: AppTypography.bodyMd),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _sessions.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (BuildContext ctx, int i) {
                    final s = _sessions[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              s.displayDeviceName,
                              style: AppTypography.bodyLg,
                            ),
                          ),
                          if (s.current)
                            const TpStatusBadge(
                              label: 'This phone',
                              color: AppColors.success,
                              showDot: false,
                            ),
                        ],
                      ),
                      subtitle: Text(
                        'Last active: ${s.lastSeenAt.toLocal().toString().split('.').first}',
                        style: AppTypography.caption,
                      ),
                      trailing: TextButton(
                        onPressed: () => _revoke(s),
                        child: Text(
                          s.current ? 'Log out' : 'Revoke',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.sevCritical,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            TpSecondaryButton(
              label: 'Log out of all devices',
              onPressed: () async {
                try {
                  await widget.auth.logoutAll();
                  if (context.mounted) Navigator.of(context).pop();
                  Get.offAllNamed<void>(AppRoutes.welcome);
                } on ApiError catch (e) {
                  if (mounted) {
                    setState(() => _error = e.userFriendlyMessage());
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.label,
    required this.onTap,
    this.trailingText,
    this.textColor = AppColors.textPrimary,
  });

  final String label;
  final VoidCallback onTap;
  final String? trailingText;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyLg.copyWith(color: textColor),
              ),
            ),
            if (trailingText != null) ...<Widget>[
              Text(trailingText!, style: AppTypography.caption),
              const SizedBox(width: AppSpacing.xs),
            ],
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: AppColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
