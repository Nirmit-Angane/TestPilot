import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import '../models/qa_models.dart';

/// Local SQLite persistence for TestPilot apps, sessions, scenarios, steps,
/// bugs, evidence, expectations, and accessibility issues.
///
/// Passwords and sensitive test credentials are never stored in SQLite.
class TestPilotDatabase {
  TestPilotDatabase([this._database]);

  static const int schemaVersion = 1;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final dbDir = await getDatabasesPath();
    final path = '$dbDir/${AppConstants.databaseFileName}';
    _database = await openDatabase(
      path,
      version: schemaVersion,
      onConfigure: (Database db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _database!;
  }

  /// Creates the 11-table schema on a provided [Database] (useful for tests).
  static Future<void> createSchema(Database db) => _onCreate(db, schemaVersion);

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE apps (
        package_name TEXT PRIMARY KEY,
        app_name TEXT NOT NULL,
        version_name TEXT NOT NULL,
        version_code INTEGER NOT NULL,
        min_sdk INTEGER NOT NULL,
        file_path TEXT NOT NULL,
        file_size_bytes INTEGER NOT NULL,
        is_installed INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sessions (
        id TEXT PRIMARY KEY,
        package_name TEXT NOT NULL,
        objective TEXT NOT NULL,
        depth TEXT NOT NULL,
        categories_json TEXT NOT NULL,
        additional_instructions TEXT NOT NULL,
        environment TEXT NOT NULL,
        status TEXT NOT NULL,
        is_demo_mode INTEGER NOT NULL DEFAULT 0,
        started_at INTEGER NOT NULL,
        ended_at INTEGER,
        FOREIGN KEY (package_name) REFERENCES apps(package_name) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE test_scenarios (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        name TEXT NOT NULL,
        priority TEXT NOT NULL,
        source TEXT NOT NULL,
        steps_json TEXT NOT NULL,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE test_cases (
        id TEXT PRIMARY KEY,
        scenario_id TEXT NOT NULL,
        session_id TEXT NOT NULL,
        title TEXT NOT NULL,
        expected_result TEXT NOT NULL,
        actual_result TEXT NOT NULL,
        status TEXT NOT NULL,
        FOREIGN KEY (scenario_id) REFERENCES test_scenarios(id) ON DELETE CASCADE,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE screens (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        screen_name TEXT NOT NULL,
        activity_name TEXT,
        first_seen_at INTEGER NOT NULL,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE elements (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        screen_id TEXT NOT NULL,
        resource_id TEXT,
        text_label TEXT,
        bounds TEXT,
        clickable INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE,
        FOREIGN KEY (screen_id) REFERENCES screens(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE steps (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        step_number INTEGER NOT NULL,
        action TEXT NOT NULL,
        screen_name TEXT NOT NULL,
        status TEXT NOT NULL,
        timestamp_seconds INTEGER NOT NULL,
        detail TEXT NOT NULL,
        screenshot_path TEXT,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE bugs (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        severity TEXT NOT NULL,
        screen_name TEXT NOT NULL,
        reproduction_steps_json TEXT NOT NULL,
        expected_result TEXT NOT NULL,
        actual_result TEXT NOT NULL,
        screenshot_path TEXT,
        video_timestamp REAL,
        confidence REAL NOT NULL,
        verification_status TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE evidence (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        bug_id TEXT,
        kind TEXT NOT NULL,
        file_path TEXT NOT NULL,
        timestamp_seconds INTEGER NOT NULL,
        caption TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE,
        FOREIGN KEY (bug_id) REFERENCES bugs(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE expectation_results (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        rule_text TEXT NOT NULL,
        result_status TEXT NOT NULL,
        notes TEXT NOT NULL,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE a11y_issues (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        screen_name TEXT NOT NULL,
        issue_type TEXT NOT NULL,
        description TEXT NOT NULL,
        severity TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_sessions_started ON sessions(started_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_scenarios_session ON test_scenarios(session_id)',
    );
    await db.execute(
      'CREATE INDEX idx_cases_session ON test_cases(session_id)',
    );
    await db.execute('CREATE INDEX idx_steps_session ON steps(session_id)');
    await db.execute('CREATE INDEX idx_bugs_session ON bugs(session_id)');
    await db.execute(
      'CREATE INDEX idx_evidence_session ON evidence(session_id)',
    );
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Reserved for future schema migrations.
  }

  Future<void> upsertApp(ApkMetadata app) async {
    final db = await database;
    await db.insert(
      'apps',
      <String, Object?>{
        'package_name': app.packageName,
        'app_name': app.appName,
        'version_name': app.versionName,
        'version_code': app.versionCode,
        'min_sdk': app.minSdk,
        'file_path': app.filePath,
        'file_size_bytes': app.fileSizeBytes,
        'is_installed': app.isInstalled ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> saveSession(TestSession session) async {
    final db = await database;
    await upsertApp(session.app);

    await db.transaction((Transaction txn) async {
      await txn.insert(
        'sessions',
        <String, Object?>{
          'id': session.id,
          'package_name': session.app.packageName,
          'objective': session.objective,
          'depth': session.depth.name,
          'categories_json': jsonEncode(
            session.categories.map((TestCategory c) => c.name).toList(),
          ),
          'additional_instructions': session.additionalInstructions,
          'environment': session.environment,
          'status': session.status,
          'is_demo_mode': session.isDemoMode ? 1 : 0,
          'started_at': session.startedAt.millisecondsSinceEpoch,
          'ended_at': session.endedAt?.millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      for (final scenario in session.scenarios) {
        await txn.insert(
          'test_scenarios',
          <String, Object?>{
            'id': scenario.id,
            'session_id': session.id,
            'name': scenario.name,
            'priority': scenario.priority,
            'source': scenario.source,
            'steps_json': jsonEncode(
              scenario.steps.map((PlannedStep s) => s.toJson()).toList(),
            ),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        for (final tc in scenario.testCases) {
          await txn.insert(
            'test_cases',
            <String, Object?>{
              'id': tc.id,
              'scenario_id': scenario.id,
              'session_id': session.id,
              'title': tc.title,
              'expected_result': tc.expectedResult,
              'actual_result': tc.actualResult,
              'status': tc.status.name,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      for (final step in session.steps) {
        await txn.insert(
          'steps',
          <String, Object?>{
            'id': step.id,
            'session_id': session.id,
            'step_number': step.stepNumber,
            'action': step.action,
            'screen_name': step.screenName,
            'status': step.status,
            'timestamp_seconds': step.timestampSeconds,
            'detail': step.detail,
            'screenshot_path': step.screenshotPath,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final bug in session.bugs) {
        await txn.insert(
          'bugs',
          <String, Object?>{
            'id': bug.id,
            'session_id': session.id,
            'title': bug.title,
            'description': bug.description,
            'severity': bug.severity,
            'screen_name': bug.screenName,
            'reproduction_steps_json': jsonEncode(bug.reproductionSteps),
            'expected_result': bug.expectedResult,
            'actual_result': bug.actualResult,
            'screenshot_path': bug.screenshotPath,
            'video_timestamp': bug.videoTimestamp,
            'confidence': bug.confidence,
            'verification_status': bug.verificationStatus,
            'created_at': DateTime.now().millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final ev in session.evidence) {
        await txn.insert(
          'evidence',
          <String, Object?>{
            'id': ev.id,
            'session_id': session.id,
            'bug_id': ev.bugId,
            'kind': ev.kind,
            'file_path': ev.filePath,
            'timestamp_seconds': ev.timestampSeconds,
            'caption': ev.caption,
            'created_at': DateTime.now().millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<Map<String, Object?>>> listSessionRows() async {
    final db = await database;
    return db.query('sessions', orderBy: 'started_at DESC');
  }

  Future<void> deleteAllSessions() async {
    final db = await database;
    await db.delete('sessions');
    await db.delete('apps');
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
