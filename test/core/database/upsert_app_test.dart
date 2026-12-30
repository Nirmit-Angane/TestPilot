import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:testpilot/core/database/testpilot_database.dart';
import 'package:testpilot/core/models/qa_models.dart';

/// Records writes. Real SQLite is not available in unit tests here.
class _FakeDb implements Database {
  bool exists = false;
  final List<String> calls = <String>[];

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    calls.add('update $table');
    return exists ? 1 : 0;
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    calls.add('insert $table ${conflictAlgorithm?.name ?? ''}'.trim());
    exists = true;
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('saving an app again updates its row, so its older tests stay', () async {
    final db = _FakeDb();
    const app = ApkMetadata(
      filePath: '',
      fileSizeBytes: 0,
      appName: 'Shop',
      packageName: 'shop',
      versionName: '1',
      versionCode: 1,
      minSdk: 30,
      isInstalled: true,
    );
    await TestPilotDatabase(db).upsertApp(app);
    await TestPilotDatabase(db).upsertApp(app);
    expect(db.calls, <String>['update apps', 'insert apps', 'update apps']);
  });
}
