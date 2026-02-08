import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'food_model.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  // Get the database (open it if it doesn't exist)
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('calman.db');
    return _database!;
  }

  // Open the database file
  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path, 
      version: 2, // Incremented version for schema change
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  // Create the table (Runs only once when app is first installed)
  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE food_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        foodName TEXT,
        calories INTEGER,
        protein INTEGER,
        carbs INTEGER,
        fat INTEGER,
        dateString TEXT,
        mealType TEXT DEFAULT 'Lunch'
      )
    ''');
  }

  // Handle database upgrades
  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add mealType column for existing installations
      await db.execute('ALTER TABLE food_logs ADD COLUMN mealType TEXT DEFAULT \"Lunch\"');
    }
  }

  // Insert a meal
  Future<int> insertFood(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('food_logs', row);
  }

  // Get today's logs
  // NEW: Get logs for a SPECIFIC date
  Future<List<Map<String, dynamic>>> getLogsByDate(String dateStr) async {
    final db = await instance.database;
    // dateStr must be 'YYYY-MM-DD'
    return await db.query(
      'food_logs',
      where: 'dateString = ?',
      whereArgs: [dateStr],
    );
  }

  // Get unique previously logged items
  Future<List<Map<String, dynamic>>> getHistory() async {
    final db = await instance.database;
    // Group by foodName to avoid duplicates (showing "Coffee" 50 times)
    return await db.rawQuery('SELECT * FROM food_logs GROUP BY foodName ORDER BY id DESC LIMIT 50');
  }


  // Delete a specific log
  Future<int> deleteFood(int id) async {
    final db = await instance.database;
    return await db.delete(
      'food_logs',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // NEW: Update an existing log
  Future<int> updateFood(Map<String, dynamic> row) async {
    final db = await instance.database;
    int id = row['id'];
    return await db.update(
      'food_logs',
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}