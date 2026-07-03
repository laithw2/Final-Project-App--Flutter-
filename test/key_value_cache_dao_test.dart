import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:final_project/core/database/app_database.dart';
import 'package:final_project/core/database/key_value_cache_dao.dart';

void main() {
  // FFI (in-process) SQLite so the DAO can run off-device.
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    AppDatabase.debugPathOverride = inMemoryDatabasePath;
    await AppDatabase.close(); // fresh in-memory db per test
  });

  tearDown(() async {
    await AppDatabase.close();
  });

  test('get returns null for a missing key', () async {
    const dao = KeyValueCacheDao();
    expect(await dao.get('nope'), isNull);
  });

  test('put then get round-trips the stored value', () async {
    const dao = KeyValueCacheDao();
    await dao.put('k1', '{"a":1}');
    expect(await dao.get('k1'), '{"a":1}');
  });

  test('put replaces the value for an existing key', () async {
    const dao = KeyValueCacheDao();
    await dao.put('k1', 'first');
    await dao.put('k1', 'second');
    expect(await dao.get('k1'), 'second');
  });

  test('remove deletes only the given key', () async {
    const dao = KeyValueCacheDao();
    await dao.put('k1', 'a');
    await dao.put('k2', 'b');

    await dao.remove('k1');

    expect(await dao.get('k1'), isNull);
    expect(await dao.get('k2'), 'b');
  });
}
