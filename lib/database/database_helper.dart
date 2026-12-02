
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDB('poulet_rouge.db');
    return _database!;
  }

  Future<Database> _initDB(String fileName) async {
    final dbPath = await getDatabasesPath();

    return await openDatabase(
      join(dbPath, fileName),
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
    );
  }

  // Creates the database tables on the first launch.
  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE food_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price INTEGER NOT NULL CHECK(price >= 0),
        category TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE order_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_date TEXT NOT NULL UNIQUE,
        target_cost INTEGER NOT NULL,
        total_cost INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        food_name TEXT NOT NULL,
        price INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        FOREIGN KEY (order_id)
          REFERENCES order_plans(id)
          ON DELETE CASCADE
      )
    ''');

    await _seedFoodItems(db);
  }

  // Populates the database with the original 20 menu items.
  Future<void> _seedFoodItems(Database db) async {
    final items = [
      {'name': 'BBQ Chicken Bowl', 'price': 1499, 'category': 'Bowls'},
      {'name': 'Lemon Chicken Bowl', 'price': 1499, 'category': 'Bowls'},
      {'name': 'Spicy Chicken Bowl', 'price': 1549, 'category': 'Bowls'},
      {'name': 'Garlic Chicken Bowl', 'price': 1499, 'category': 'Bowls'},
      {'name': 'Double Chicken Bowl', 'price': 1899, 'category': 'Bowls'},
      {'name': 'Vegetarian Bowl', 'price': 1199, 'category': 'Bowls'},
      {'name': 'Extra Chicken', 'price': 499, 'category': 'Extras'},
      {'name': 'Brown Rice', 'price': 299, 'category': 'Sides'},
      {'name': 'White Rice', 'price': 299, 'category': 'Sides'},
      {'name': 'Quinoa', 'price': 349, 'category': 'Sides'},
      {'name': 'Mixed Greens', 'price': 249, 'category': 'Sides'},
      {'name': 'Black Beans', 'price': 199, 'category': 'Toppings'},
      {'name': 'Corn', 'price': 149, 'category': 'Toppings'},
      {'name': 'Cucumber', 'price': 149, 'category': 'Toppings'},
      {'name': 'Tomatoes', 'price': 149, 'category': 'Toppings'},
      {'name': 'Avocado', 'price': 299, 'category': 'Toppings'},
      {'name': 'Feta Cheese', 'price': 199, 'category': 'Toppings'},
      {'name': 'Bottled Water', 'price': 199, 'category': 'Drinks'},
      {'name': 'Soft Drink', 'price': 249, 'category': 'Drinks'},
      {'name': 'Sparkling Water', 'price': 299, 'category': 'Drinks'},
    ];

    final batch = db.batch();

    for (final item in items) {
      batch.insert('food_items', item);
    }

    await batch.commit(noResult: true);
  }

  // Retrieves all food items.
  Future<List<Map<String, dynamic>>> getFoodItems() async {
    final db = await database;
    return await db.query('food_items', orderBy: 'id ASC');
  }

  // Adds a new food item.
  Future<int> addFoodItem({
    required String name,
    required int price,
    required String category,
  }) async {
    if (name.trim().isEmpty ||
        category.trim().isEmpty ||
        price < 0) {
      throw ArgumentError('Invalid food item.');
    }

    final db = await database;

    return await db.insert('food_items', {
      'name': name.trim(),
      'price': price,
      'category': category.trim(),
    });
  }

  // Updates an existing food item.
  Future<int> updateFoodItem({
    required int id,
    required String name,
    required int price,
    required String category,
  }) async {
    if (name.trim().isEmpty ||
        category.trim().isEmpty ||
        price < 0) {
      throw ArgumentError('Invalid food item.');
    }

    final db = await database;

    return await db.update(
      'food_items',
      {
        'name': name.trim(),
        'price': price,
        'category': category.trim(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Deletes a food item from the menu.
  Future<int> deleteFoodItem(int id) async {
    final db = await database;

    return await db.delete(
      'food_items',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Calculates and validates the order total.
  int _validateOrder(
      int targetCost,
      List<Map<String, dynamic>> items,
      ) {
    if (items.isEmpty || targetCost <= 0) {
      throw ArgumentError('Invalid order plan.');
    }

    int totalCost = 0;

    for (final item in items) {
      final price = item['price'] as int;
      final quantity = (item['quantity'] ?? 1) as int;

      if (price < 0 || quantity <= 0) {
        throw ArgumentError('Invalid order item.');
      }

      totalCost += price * quantity;
    }

    if (totalCost > targetCost) {
      throw ArgumentError('Order exceeds the target cost.');
    }

    return totalCost;
  }

  // Inserts all food items belonging to an order.
  Future<void> _insertOrderItems(
      Transaction txn,
      int orderId,
      List<Map<String, dynamic>> items,
      ) async {
    for (final item in items) {
      await txn.insert('order_items', {
        'order_id': orderId,
        'food_name': item['name'],
        'price': item['price'],
        'quantity': item['quantity'] ?? 1,
      });
    }
  }

  // Saves a new order using a database transaction.
  Future<bool> saveOrderPlan({
    required String orderDate,
    required int targetCost,
    required List<Map<String, dynamic>> items,
  }) async {
    final totalCost = _validateOrder(targetCost, items);
    final db = await database;

    return await db.transaction((txn) async {
      final existing = await txn.query(
        'order_plans',
        where: 'order_date = ?',
        whereArgs: [orderDate],
      );

      if (existing.isNotEmpty) return false;

      final orderId = await txn.insert('order_plans', {
        'order_date': orderDate,
        'target_cost': targetCost,
        'total_cost': totalCost,
      });

      await _insertOrderItems(txn, orderId, items);

      return true;
    });
  }

  // Retrieves all orders or searches by a particular date.
  Future<List<Map<String, dynamic>>> getOrderPlans({
    String? orderDate,
  }) async {
    final db = await database;

    return await db.transaction((txn) async {
      final plans = await txn.query(
        'order_plans',
        where: orderDate == null ? null : 'order_date = ?',
        whereArgs: orderDate == null ? null : [orderDate],
        orderBy: 'order_date DESC',
      );

      final List<Map<String, dynamic>> results = [];

      for (final plan in plans) {
        final items = await txn.query(
          'order_items',
          where: 'order_id = ?',
          whereArgs: [plan['id']],
          orderBy: 'id ASC',
        );

        results.add({
          ...plan,
          'items': items,
        });
      }

      return results;
    });
  }

  // Updates an existing order and replaces its selected items.
  Future<bool> updateOrderPlan({
    required int id,
    required String orderDate,
    required int targetCost,
    required List<Map<String, dynamic>> items,
  }) async {
    final totalCost = _validateOrder(targetCost, items);
    final db = await database;

    return await db.transaction((txn) async {
      final existing = await txn.query(
        'order_plans',
        where: 'order_date = ? AND id != ?',
        whereArgs: [orderDate, id],
      );

      if (existing.isNotEmpty) return false;

      final updated = await txn.update(
        'order_plans',
        {
          'order_date': orderDate,
          'target_cost': targetCost,
          'total_cost': totalCost,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      if (updated == 0) {
        throw StateError('Order plan not found.');
      }

      await txn.delete(
        'order_items',
        where: 'order_id = ?',
        whereArgs: [id],
      );

      await _insertOrderItems(txn, id, items);

      return true;
    });
  }

  // Deletes an order and its associated food items.
  Future<int> deleteOrderPlan(int id) async {
    final db = await database;

    return await db.delete(
      'order_plans',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
