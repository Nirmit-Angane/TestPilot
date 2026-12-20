/// Authenticated user returned by `/v1/auth/*` and `/v1/me`.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.emailVerified,
    required this.plan,
    required this.identities,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String email;
  final bool emailVerified;
  final String plan; // 'free' | 'pro' | 'team'
  final List<String> identities;
  final DateTime createdAt;

  bool get hasPassword => identities.contains('password');

  String get displayPlan {
    if (plan.isEmpty) return 'Free';
    return plan[0].toUpperCase() + plan.substring(1);
  }

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        email: (j['email'] ?? '').toString(),
        emailVerified: (j['emailVerified'] as bool?) ?? false,
        plan: (j['plan'] as String?) ?? 'free',
        identities: List<String>.from(
          (j['identities'] as List<dynamic>?) ?? const <String>[],
        ),
        createdAt: DateTime.tryParse((j['createdAt'] ?? '').toString()) ??
            DateTime.now().toUtc(),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'email': email,
        'emailVerified': emailVerified,
        'plan': plan,
        'identities': identities,
        'createdAt': createdAt.toIso8601String(),
      };
}

/// Response from `POST /v1/auth/signup` and `POST /v1/auth/resend-code`.
class SignupCodeResponse {
  const SignupCodeResponse({
    required this.email,
    required this.resendAvailableInSec,
  });

  final String email;
  final int resendAvailableInSec;
}

/// Identity entry returned by `GET /v1/me/identities`.
class LinkedIdentity {
  const LinkedIdentity({
    required this.provider,
    required this.linkedAt,
    this.email,
  });

  final String provider;
  final DateTime linkedAt;
  final String? email;

  factory LinkedIdentity.fromJson(Map<String, dynamic> j) => LinkedIdentity(
        provider: j['provider'] as String,
        linkedAt: DateTime.parse(j['linkedAt'] as String),
        email: j['email'] as String?,
      );
}

/// Active session entry returned by `GET /v1/me/sessions`.
class UserSession {
  const UserSession({
    required this.id,
    required this.deviceName,
    required this.lastSeenAt,
    required this.current,
  });

  final String id;
  final String? deviceName;
  final DateTime lastSeenAt;
  final bool current;

  String get displayDeviceName =>
      (deviceName == null || deviceName!.trim().isEmpty)
          ? 'Unknown device'
          : deviceName!.trim();

  factory UserSession.fromJson(Map<String, dynamic> j) => UserSession(
        id: j['id'] as String,
        deviceName: j['deviceName'] as String?,
        lastSeenAt: DateTime.parse(j['lastSeenAt'] as String),
        current: (j['current'] as bool?) ?? false,
      );
}

/// Strict whitelisted settings document synced via `/v1/me/settings`.
class SettingsDoc {
  const SettingsDoc({
    this.schema = 1,
    required this.depth,
    required this.trickyInputs,
    required this.rotationTest,
    required this.neverTap,
    required this.visionChecks,
    required this.deleteTestsOlderThanDays,
    required this.dismissedTips,
  });

  static const List<String> defaultNeverTap = <String>[
    'Pay',
    'Buy',
    'Delete account',
    'Send',
    'Call',
    'Logout',
  ];

  static const SettingsDoc defaults = SettingsDoc(
    schema: 1,
    depth: 'quick',
    trickyInputs: true,
    rotationTest: false,
    neverTap: defaultNeverTap,
    visionChecks: false,
    deleteTestsOlderThanDays: 30,
    dismissedTips: <String>[],
  );

  final int schema;
  final String depth; // 'quick' | 'standard' | 'deep'
  final bool trickyInputs;
  final bool rotationTest;
  final List<String> neverTap;
  final bool visionChecks;
  final int deleteTestsOlderThanDays;
  final List<String> dismissedTips;

  /// Enforces server validation rules (max items/lengths, valid depth & retention range).
  SettingsDoc sanitized() {
    final safeDepth =
        (depth == 'quick' || depth == 'standard' || depth == 'deep')
            ? depth
            : 'quick';
    final safeNeverTap = neverTap
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .map((String s) => s.length > 40 ? s.substring(0, 40) : s)
        .take(50)
        .toList();
    final safeTips = dismissedTips
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .map((String s) => s.length > 60 ? s.substring(0, 60) : s)
        .take(50)
        .toList();
    final safeDays = deleteTestsOlderThanDays.clamp(1, 365);

    return SettingsDoc(
      schema: 1,
      depth: safeDepth,
      trickyInputs: trickyInputs,
      rotationTest: rotationTest,
      neverTap: safeNeverTap,
      visionChecks: visionChecks,
      deleteTestsOlderThanDays: safeDays,
      dismissedTips: safeTips,
    );
  }

  factory SettingsDoc.fromJson(Map<String, dynamic> j) {
    final testDefaults =
        (j['testDefaults'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final ai = (j['ai'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final privacy =
        (j['privacy'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final ui = (j['ui'] as Map<String, dynamic>?) ?? <String, dynamic>{};

    return SettingsDoc(
      schema: (j['schema'] as int?) ?? 1,
      depth: (testDefaults['depth'] as String?) ?? 'quick',
      trickyInputs: (testDefaults['trickyInputs'] as bool?) ?? true,
      rotationTest: (testDefaults['rotationTest'] as bool?) ?? false,
      neverTap: List<String>.from(
        (testDefaults['neverTap'] as List<dynamic>?) ?? defaultNeverTap,
      ),
      visionChecks: (ai['visionChecks'] as bool?) ?? false,
      deleteTestsOlderThanDays:
          (privacy['deleteTestsOlderThanDays'] as int?) ?? 30,
      dismissedTips: List<String>.from(
        (ui['dismissedTips'] as List<dynamic>?) ?? const <String>[],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    final clean = sanitized();
    return <String, dynamic>{
      'schema': 1,
      'testDefaults': <String, dynamic>{
        'depth': clean.depth,
        'trickyInputs': clean.trickyInputs,
        'rotationTest': clean.rotationTest,
        'neverTap': clean.neverTap,
      },
      'ai': <String, dynamic>{'visionChecks': clean.visionChecks},
      'privacy': <String, dynamic>{
        'deleteTestsOlderThanDays': clean.deleteTestsOlderThanDays,
      },
      'ui': <String, dynamic>{'dismissedTips': clean.dismissedTips},
    };
  }
}

/// Versioned response from `GET /v1/me/settings` and `PUT /v1/me/settings`.
class SettingsSyncState {
  const SettingsSyncState({
    required this.version,
    required this.settings,
  });

  final int version;
  final SettingsDoc settings;

  factory SettingsSyncState.fromJson(Map<String, dynamic> j) =>
      SettingsSyncState(
        version: (j['version'] as int?) ?? 1,
        settings: SettingsDoc.fromJson(
          (j['settings'] as Map<String, dynamic>?) ?? <String, dynamic>{},
        ),
      );
}

/// Model entry from `GET /v1/model/manifest`.
class ManifestModelEntry {
  const ManifestModelEntry({
    required this.id,
    required this.name,
    required this.version,
    required this.sizeBytes,
    required this.sha256,
    required this.url,
    required this.runtime,
    required this.minFreeStorageBytes,
    required this.license,
  });

  final String id;
  final String name;
  final String version;
  final int sizeBytes;
  final String sha256;
  final String url;
  final String runtime;
  final int minFreeStorageBytes;
  final String license;

  /// Integration Guide §14: all-zero hash or example.com indicates placeholder manifest.
  bool get isPlaceholder {
    final cleanHash = sha256.trim().toLowerCase();
    final allZeros = cleanHash.isEmpty ||
        RegExp(r'^0+$').hasMatch(cleanHash);
    return allZeros || url.contains('models.example.com');
  }

  factory ManifestModelEntry.fromJson(Map<String, dynamic> j) =>
      ManifestModelEntry(
        id: (j['id'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        version: (j['version'] as String?) ?? '',
        sizeBytes: (j['sizeBytes'] as int?) ?? 0,
        sha256: (j['sha256'] as String?) ?? '',
        url: (j['url'] as String?) ?? '',
        runtime: (j['runtime'] as String?) ?? '',
        minFreeStorageBytes: (j['minFreeStorageBytes'] as int?) ?? 0,
        license: (j['license'] as String?) ?? '',
      );
}

/// Response from `GET /v1/app/latest`.
class AppLatestInfo {
  const AppLatestInfo({
    required this.versionName,
    required this.versionCode,
    required this.minSupportedVersionCode,
    this.apkUrl,
    this.notes,
  });

  final String versionName;
  final int versionCode;
  final int minSupportedVersionCode;
  final String? apkUrl;
  final String? notes;

  factory AppLatestInfo.fromJson(Map<String, dynamic> j) => AppLatestInfo(
        versionName: (j['versionName'] as String?) ?? '1.0.0',
        versionCode: (j['versionCode'] as int?) ?? 1,
        minSupportedVersionCode: (j['minSupportedVersionCode'] as int?) ?? 1,
        apkUrl: j['apkUrl'] as String?,
        notes: j['notes'] as String?,
      );
}
