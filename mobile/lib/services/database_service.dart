import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/receipt.dart';

class DatabaseService {
  DatabaseService._();
  static final instance = DatabaseService._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final path = p.join(await getDatabasesPath(), 'receipt_flow.db');
    _database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE receipts (
            id TEXT PRIMARY KEY,
            merchant_name TEXT NOT NULL,
            business_number TEXT,
            address TEXT,
            paid_at TEXT NOT NULL,
            total INTEGER NOT NULL DEFAULT 0,
            image_path TEXT NOT NULL,
            raw_ocr_text TEXT,
            category TEXT NOT NULL DEFAULT '미분류',
            sync_status TEXT NOT NULL DEFAULT 'local',
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX receipts_paid_at_idx ON receipts(paid_at DESC)',
        );
      },
    );
    return _database!;
  }

  Future<void> save(ReceiptRecord receipt) async {
    final db = await database;
    await db.insert(
      'receipts',
      receipt.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ReceiptRecord>> list({DateTime? from, DateTime? to}) async {
    final db = await database;
    final clauses = <String>[];
    final args = <Object?>[];
    if (from != null) {
      clauses.add('paid_at >= ?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      clauses.add('paid_at < ?');
      args.add(to.add(const Duration(days: 1)).toIso8601String());
    }
    final maps = await db.query(
      'receipts',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: args,
      orderBy: 'paid_at DESC',
    );
    return maps.map(ReceiptRecord.fromMap).toList();
  }

  Future<void> markSynced(String id) async {
    final db = await database;
    await db.update(
      'receipts',
      {
        'sync_status': 'synced',
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
