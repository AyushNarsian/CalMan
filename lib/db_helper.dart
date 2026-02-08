import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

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
  // Add this to DatabaseHelper class
  Future<List<Map<String, dynamic>>> getHistory() async {
    final db = await instance.database;
    // DISTINCT ensures we don't see "Apple" 50 times.
    return await db.rawQuery('SELECT DISTINCT foodName, calories, protein, carbs, fat FROM food_logs ORDER BY id DESC');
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

  /// Get daily calorie/macro totals for the last [days] days (for charts)
  Future<List<Map<String, dynamic>>> getDailyTotals(int days) async {
    final db = await instance.database;
    final endDate = DateTime.now();
    final startDate = endDate.subtract(Duration(days: days - 1));

    String start = startDate.toIso8601String().split('T')[0];
    String end = endDate.toIso8601String().split('T')[0];

    return await db.rawQuery('''
      SELECT dateString,
             SUM(calories) as totalCals,
             SUM(protein) as totalProt,
             SUM(carbs) as totalCarbs,
             SUM(fat) as totalFat,
             COUNT(*) as mealCount
      FROM food_logs
      WHERE dateString >= ? AND dateString <= ?
      GROUP BY dateString
      ORDER BY dateString ASC
    ''', [start, end]);
  }

  /// Get daily totals for a given month (for PDF report)
  Future<List<Map<String, dynamic>>> getMonthlyLogs(int year, int month) async {
    final db = await instance.database;
    String monthStr = month.toString().padLeft(2, '0');
    String prefix = '$year-$monthStr';

    return await db.rawQuery('''
      SELECT dateString,
             SUM(calories) as totalCals,
             SUM(protein) as totalProt,
             SUM(carbs) as totalCarbs,
             SUM(fat) as totalFat,
             COUNT(*) as mealCount
      FROM food_logs
      WHERE dateString LIKE ?
      GROUP BY dateString
      ORDER BY dateString ASC
    ''', ['$prefix%']);
  }
}