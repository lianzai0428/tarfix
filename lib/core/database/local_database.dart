import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:tarfix/features/reporting/repositories/reporting_local_schema.dart';

// access the database using final db = await LocalDatabase().database;
// instead of final db = await LocalDatabase.instance.database;
// both also can just some code diff for singleton pattern but the same thing
//we use factory method
// *USE THIS CONVENTION* ---> final db = await LocalDatabase().database;

class LocalDatabase {
  static final LocalDatabase _instance =
  LocalDatabase._internal();

  factory LocalDatabase() => _instance;

  LocalDatabase._internal();

  Future<Database>? _database;

  // Get database instance
  Future<Database> get database async {
    return await (_database ??= _initDatabase());
  }

  // Initialize database
  Future<Database> _initDatabase() async {
    final directory = await getDatabasesPath();
    final path = join(directory, 'tarfix.db');

    return await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        // Enable foreign key enforcement
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate, //Runs when the database is first created
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Local tables will be added in Phase 2.
    // in Phase 2, we must coordinate schema versions and implement onUpgrade as well as onCreate.
    // Otherwise, existing installations will not receive the new tables.
    await createReportingTables(db);
  }
}