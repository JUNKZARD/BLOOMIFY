import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();
  static const int databaseVersion = 3;
  static const String databaseName = 'bloomify.db';

  Database? _database;
  Future<Database>? _openingDatabase;

  Future<Database> get database async {
    if (_database != null) return _database!;
    if (_openingDatabase != null) return _openingDatabase!;

    _openingDatabase = _openDatabase();
    try {
      _database = await _openingDatabase;
      return _database!;
    } finally {
      _openingDatabase = null;
    }
  }

  Future<Database> _openDatabase() async {
    final databasesPath = await getDatabasesPath();
    final path = p.join(databasesPath, databaseName);

    return openDatabase(
      path,
      version: databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: onCreate,
      onUpgrade: onUpgrade,
    );
  }

  static Future<void> onCreate(Database db, int version) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE flowers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL COLLATE NOCASE UNIQUE,
        price_per_stem INTEGER NOT NULL CHECK(price_per_stem >= 0),
        stock_stems INTEGER NOT NULL DEFAULT 0 CHECK(stock_stems >= 0),
        unit TEXT NOT NULL DEFAULT 'tangkai',
        low_stock_threshold INTEGER NOT NULL DEFAULT 5 CHECK(low_stock_threshold >= 0),
        is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1)),
        created_at INTEGER NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE arrangements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL CHECK(type IN ('bouquet', 'table_flower', 'congratulatory_board')),
        price INTEGER NOT NULL CHECK(price >= 0),
        description TEXT,
        image_path TEXT,
        is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1)),
        created_at INTEGER NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE arrangement_flowers (
        arrangement_id INTEGER NOT NULL,
        flower_id INTEGER NOT NULL,
        stems_per_unit INTEGER NOT NULL CHECK(stems_per_unit > 0),
        PRIMARY KEY (arrangement_id, flower_id),
        FOREIGN KEY (arrangement_id) REFERENCES arrangements(id) ON DELETE CASCADE,
        FOREIGN KEY (flower_id) REFERENCES flowers(id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        email TEXT,
        address TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER,
        customer_name TEXT NOT NULL,
        customer_phone TEXT NOT NULL,
        delivery_address TEXT NOT NULL,
        delivery_distance_km REAL NOT NULL CHECK(delivery_distance_km >= 0),
        delivery_at INTEGER NOT NULL,
        greeting_card TEXT NOT NULL DEFAULT '',
        subtotal INTEGER NOT NULL CHECK(subtotal >= 0),
        shipping_fee INTEGER NOT NULL CHECK(shipping_fee >= 0),
        total INTEGER NOT NULL CHECK(total >= 0),
        status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending', 'processing', 'ready', 'completed', 'rejected', 'cancelled')),
        delivery_status TEXT NOT NULL DEFAULT 'waiting' CHECK(delivery_status IN ('waiting', 'on_delivery', 'delivered')),
        rejection_reason TEXT,
        created_at INTEGER NOT NULL,
        processed_at INTEGER,
        FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE SET NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        arrangement_id INTEGER,
        name_snapshot TEXT NOT NULL,
        arrangement_type TEXT NOT NULL CHECK(arrangement_type IN ('bouquet', 'table_flower', 'congratulatory_board')),
        quantity INTEGER NOT NULL CHECK(quantity > 0),
        unit_price INTEGER NOT NULL CHECK(unit_price >= 0),
        line_total INTEGER NOT NULL CHECK(line_total >= 0),
        FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
        FOREIGN KEY (arrangement_id) REFERENCES arrangements(id) ON DELETE SET NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE order_item_flowers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_item_id INTEGER NOT NULL,
        flower_id INTEGER NOT NULL,
        flower_name_snapshot TEXT NOT NULL,
        stems_required INTEGER NOT NULL CHECK(stems_required > 0),
        FOREIGN KEY (order_item_id) REFERENCES order_items(id) ON DELETE CASCADE,
        FOREIGN KEY (flower_id) REFERENCES flowers(id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE stock_movements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        flower_id INTEGER NOT NULL,
        order_id INTEGER,
        quantity_change INTEGER NOT NULL CHECK(quantity_change != 0),
        reason TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (flower_id) REFERENCES flowers(id) ON DELETE RESTRICT,
        FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE SET NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE important_dates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        event_type TEXT NOT NULL DEFAULT 'custom' CHECK(event_type IN ('birthday', 'anniversary', 'custom')),
        title TEXT NOT NULL,
        date_at INTEGER NOT NULL,
        note TEXT,
        is_recurring INTEGER NOT NULL DEFAULT 0 CHECK(is_recurring IN (0, 1)),
        is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1)),
        created_at INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE
      )
    ''');

    batch.execute('CREATE INDEX idx_orders_status ON orders(status)');
    batch.execute('CREATE INDEX idx_orders_delivery_at ON orders(delivery_at)');
    batch.execute(
      'CREATE INDEX idx_order_items_order_id ON order_items(order_id)',
    );
    batch.execute(
      'CREATE INDEX idx_order_item_flowers_item_id ON order_item_flowers(order_item_id)',
    );
    batch.execute(
      'CREATE INDEX idx_important_dates_customer_id ON important_dates(customer_id)',
    );

    await batch.commit();
  }

  static Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute(
        "ALTER TABLE flowers ADD COLUMN unit TEXT NOT NULL DEFAULT 'tangkai'",
      );
      await db.execute(
        'ALTER TABLE flowers ADD COLUMN is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1))',
      );
    }

    if (oldVersion < 3 && newVersion >= 3) {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'important_dates'",
      );
      if (tables.isEmpty) return;
      final columns = await db.rawQuery('PRAGMA table_info(important_dates)');
      final columnNames = columns
          .map((column) => column['name'] as String)
          .toSet();
      if (!columnNames.contains('event_type')) {
        await db.execute(
          "ALTER TABLE important_dates ADD COLUMN event_type TEXT NOT NULL DEFAULT 'custom' CHECK(event_type IN ('birthday', 'anniversary', 'custom'))",
        );
      }
      if (!columnNames.contains('is_recurring')) {
        await db.execute(
          'ALTER TABLE important_dates ADD COLUMN is_recurring INTEGER NOT NULL DEFAULT 0 CHECK(is_recurring IN (0, 1))',
        );
      }
      if (!columnNames.contains('is_active')) {
        await db.execute(
          'ALTER TABLE important_dates ADD COLUMN is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1))',
        );
      }
      if (!columnNames.contains('created_at')) {
        await db.execute(
          'ALTER TABLE important_dates ADD COLUMN created_at INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
