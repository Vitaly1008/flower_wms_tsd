import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'alpha_wms_offline.db');
    return await openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    print('📦 Создание базы данных версии $version');

    // Таблица для офлайн-транзакций
    await db.execute('''
      CREATE TABLE offline_transactions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_id TEXT UNIQUE NOT NULL,
        operation_type TEXT NOT NULL,
        barcode TEXT NOT NULL,
        payload TEXT NOT NULL,
        device_id TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        synced_at INTEGER,
        is_synced INTEGER DEFAULT 0,
        retry_count INTEGER DEFAULT 0,
        error_message TEXT
      )
    ''');

    // Индексы
    await db.execute('''
      CREATE INDEX idx_transactions_synced 
      ON offline_transactions(is_synced, created_at)
    ''');

    await db.execute('''
      CREATE INDEX idx_transactions_device 
      ON offline_transactions(device_id, is_synced)
    ''');

    // Таблица для кэша коробок
    await db.execute('''
      CREATE TABLE boxes_cache(
        box_id TEXT PRIMARY KEY,
        barcode TEXT NOT NULL UNIQUE,
        box_number INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        product_ean13 TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        grade TEXT NOT NULL,
        location_code TEXT,
        status TEXT,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_boxes_barcode ON boxes_cache(barcode)
    ''');

    // Таблица для кэша локаций
    await db.execute('''
      CREATE TABLE locations_cache(
        location_id TEXT PRIMARY KEY,
        code TEXT NOT NULL UNIQUE,
        name TEXT,
        barcode TEXT,
        updated_at INTEGER NOT NULL
      )
    ''');

    print('✅ База данных создана');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    print('📦 Обновление базы данных с $oldVersion до $newVersion');

    if (oldVersion < 2) {
      // Добавляем новые таблицы если нужно
      await db.execute('''
        CREATE TABLE IF NOT EXISTS locations_cache(
          location_id TEXT PRIMARY KEY,
          code TEXT NOT NULL UNIQUE,
          name TEXT,
          barcode TEXT,
          updated_at INTEGER NOT NULL
        )
      ''');
    }

    print('✅ База данных обновлена');
  }

  // ============================================================
  // ВСПОМОГАТЕЛЬНЫЕ МЕТОДЫ
  // ============================================================

  /// Проверка существования таблицы
  Future<bool> tableExists(String tableName) async {
    final db = await database;
    final result = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      [tableName],
    );
    return result.isNotEmpty;
  }

  /// Получение количества записей в таблице
  Future<int> getCount(String tableName,
      {String? where, List<dynamic>? whereArgs}) async {
    final db = await database;
    final result = await db.query(
      tableName,
      columns: ['COUNT(*) as count'],
      where: where,
      whereArgs: whereArgs,
    );
    return (result.first['count'] as int?) ?? 0;
  }

  /// Очистка таблицы
  Future<void> clearTable(String tableName) async {
    final db = await database;
    await db.delete(tableName);
    print('🗑️ Таблица $tableName очищена');
  }
}
