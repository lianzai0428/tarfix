import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../../features/reporting/repositories/reporting_local_schema.dart';
import '../../features/resources/repositories/resources_local_schema.dart';
import '../../features/operations/repositories/operations_local_schema.dart';

class LocalDatabase {
  static final LocalDatabase _instance =
  LocalDatabase._internal();

  factory LocalDatabase() => _instance;

  LocalDatabase._internal();

  Future<Database>? _database;

  Future<Database> get database async {
    if (_database == null) {
      _database = _initDatabase();
    }

    return await _database!;
  }

  Future<Database> _initDatabase() async {
    final directory = await getDatabasesPath();
    final path = join(directory, 'tarfix.db');

    return await openDatabase(
      path,
      version: 2,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await createReportingTables(db);
        await createResourceTables(db);
        await createOperationsTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await createReportingTables(db);
        await createResourceTables(db);
        await createOperationsTables(db);
      },
    );
  }
}