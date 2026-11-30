import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/dates.dart';
import 'finance_repository.dart';
import 'models.dart';

class SqliteFinanceRepository implements FinanceRepository {
  SqliteFinanceRepository(this._db, this._directory);

  final Database _db;
  final String _directory;

  String get _backupPath => p.join(_directory, 'dirhamwise_backup.json');

  static Future<SqliteFinanceRepository> open({String? databasesPath}) async {
    final directory =
        databasesPath ?? (await getApplicationSupportDirectory()).path;
    final db = await openDatabase(
      p.join(directory, 'finance.db'),
      version: 1,
      onOpen: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
        await database.execute('PRAGMA busy_timeout = 5000');
        await database.execute('PRAGMA journal_mode = WAL');
        await database.execute('PRAGMA synchronous = FULL');
        await _ensureSchema(database);
      },
    );
    return SqliteFinanceRepository(db, directory);
  }

  static Future<void> _ensureSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transactions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          type TEXT NOT NULL CHECK (type IN ('EXPENSE', 'INCOME')),
          amount_cents INTEGER NOT NULL CHECK (amount_cents > 0),
          category TEXT NOT NULL,
          location TEXT NOT NULL DEFAULT '',
          note TEXT NOT NULL DEFAULT '',
          transaction_date TEXT NOT NULL,
          created_at TEXT NOT NULL,
          version INTEGER NOT NULL DEFAULT 1 CHECK(version > 0)
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_date
          ON transactions(transaction_date)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_type_date
          ON transactions(type, transaction_date)
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
          setting_key TEXT PRIMARY KEY,
          setting_value TEXT NOT NULL
      )
    ''');
    await db.execute(
      "INSERT OR IGNORE INTO settings(setting_key, setting_value) VALUES ('opening_balance_cents', '0')",
    );

    final columns = await db.rawQuery('PRAGMA table_info(transactions)');
    if (!columns.any((column) => column['name'] == 'version')) {
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN version INTEGER NOT NULL DEFAULT 1 CHECK(version > 0)',
      );
    }
  }

  Future<void> close() => _db.close();

  @override
  Future<void> createBackup() async {
    final rows = await _db.rawQuery('''
      SELECT id, type, amount_cents, category, location, note,
             transaction_date, created_at, version
      FROM transactions
      ORDER BY id
    ''');
    final payload = <String, Object?>{
      'formatVersion': 1,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'openingBalanceCents': await getOpeningBalanceCents(),
      'transactions': rows
          .map(
            (row) => <String, Object?>{
              'id': row['id'],
              'type': row['type'],
              'amount_cents': row['amount_cents'],
              'category': row['category'],
              'location': row['location'],
              'note': row['note'],
              'transaction_date': row['transaction_date'],
              'created_at': row['created_at'],
              'version': row['version'],
            },
          )
          .toList(),
    };

    final temporary = File(
      '$_backupPath.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    await temporary.writeAsString(jsonEncode(payload), flush: true);
    await temporary.rename(_backupPath);
  }

  @override
  Future<int> getOpeningBalanceCents() async {
    final rows = await _db.rawQuery(
      "SELECT setting_value FROM settings WHERE setting_key = 'opening_balance_cents'",
    );
    if (rows.isEmpty) return 0;
    return int.tryParse(rows.first['setting_value'] as String) ?? 0;
  }

  @override
  Future<void> setOpeningBalanceCents(int cents) async {
    await _db.rawInsert(
      "INSERT INTO settings(setting_key, setting_value) VALUES ('opening_balance_cents', ?) "
      'ON CONFLICT(setting_key) DO UPDATE SET setting_value = excluded.setting_value',
      [cents.toString()],
    );
    await createBackup();
  }

  @override
  Future<int> getCurrentBalanceCents() async {
    final rows = await _db.rawQuery('''
      SELECT COALESCE((SELECT CAST(setting_value AS INTEGER) FROM settings
                       WHERE setting_key = 'opening_balance_cents'), 0)
           + COALESCE((SELECT SUM(CASE WHEN type = 'INCOME' THEN amount_cents
                                       ELSE -amount_cents END) FROM transactions), 0)
             AS balance_cents
    ''');
    return (rows.first['balance_cents'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> getBalanceCentsAt(DateTime to) async {
    final rows = await _db.rawQuery(
      '''
      SELECT COALESCE((SELECT CAST(setting_value AS INTEGER) FROM settings
                       WHERE setting_key = 'opening_balance_cents'), 0)
           + COALESCE((SELECT SUM(CASE WHEN type = 'INCOME' THEN amount_cents
                                       ELSE -amount_cents END)
                       FROM transactions WHERE transaction_date <= ?), 0)
             AS balance_cents
    ''',
      [AppDates.iso(to)],
    );
    return (rows.first['balance_cents'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<PeriodSummary> getSummary(DateTime from, DateTime to) async {
    if (from.isAfter(to)) {
      throw ArgumentError('from must not be after to');
    }
    final rows = await _db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'INCOME' THEN amount_cents ELSE 0 END), 0) AS income_cents,
        COALESCE(SUM(CASE WHEN type = 'EXPENSE' THEN amount_cents ELSE 0 END), 0) AS expense_cents
      FROM transactions
      WHERE transaction_date BETWEEN ? AND ?
    ''',
      [AppDates.iso(from), AppDates.iso(to)],
    );
    final row = rows.first;
    return PeriodSummary(
      openingBalanceCents: await getOpeningBalanceCents(),
      incomeCents: (row['income_cents'] as num?)?.toInt() ?? 0,
      expenseCents: (row['expense_cents'] as num?)?.toInt() ?? 0,
      currentBalanceCents: await getCurrentBalanceCents(),
    );
  }

  @override
  Future<int> create(FinanceTransaction transaction) async {
    final id = await _db.insert('transactions', {
      'type': transaction.type.dbValue,
      'amount_cents': transaction.amountCents,
      'category': transaction.category,
      'location': transaction.location,
      'note': transaction.note,
      'transaction_date': AppDates.iso(transaction.date),
      'created_at': transaction.createdAt.toUtc().toIso8601String(),
    });
    await createBackup();
    return id;
  }

  @override
  Future<void> update(FinanceTransaction transaction) async {
    final changed = await _db.update(
      'transactions',
      {
        'type': transaction.type.dbValue,
        'amount_cents': transaction.amountCents,
        'category': transaction.category,
        'location': transaction.location,
        'note': transaction.note,
        'transaction_date': AppDates.iso(transaction.date),
        'version': transaction.version + 1,
      },
      where: 'id = ? AND version = ?',
      whereArgs: [transaction.id, transaction.version],
    );
    if (changed == 0) {
      throw StateError(
        'Transaction was changed or removed by another window. Refresh and try again.',
      );
    }
    await createBackup();
  }

  @override
  Future<void> delete(int id, int version) async {
    final removed = await _db.delete(
      'transactions',
      where: 'id = ? AND version = ?',
      whereArgs: [id, version],
    );
    if (removed == 0) {
      throw StateError(
        'Transaction was changed or removed by another window. Refresh and try again.',
      );
    }
    await createBackup();
  }

  @override
  Future<void> clearTransactions() async {
    await _db.delete('transactions');
    await _db.delete('sqlite_sequence', where: "name = 'transactions'");
    await createBackup();
  }

  @override
  Future<List<FinanceTransaction>> findRecent(int limit) async {
    if (limit <= 0) return const [];
    final rows = await _db.rawQuery(
      '''
      SELECT id, type, amount_cents, category, location, note,
             transaction_date, created_at, version
      FROM transactions
      ORDER BY transaction_date DESC, created_at DESC
      LIMIT ?
    ''',
      [limit],
    );
    return rows.map(_rowToTransaction).toList();
  }

  @override
  Future<List<CategoryTotal>> getCategoryTotals(
    DateTime from,
    DateTime to,
    TransactionType type,
  ) async {
    final rows = await _db.rawQuery(
      '''
      SELECT category, SUM(amount_cents) AS total_cents, COUNT(*) AS transaction_count
      FROM transactions
      WHERE transaction_date BETWEEN ? AND ? AND type = ?
      GROUP BY category
      ORDER BY total_cents DESC, category COLLATE NOCASE
    ''',
      [AppDates.iso(from), AppDates.iso(to), type.dbValue],
    );
    return rows
        .map(
          (row) => CategoryTotal(
            category: row['category'] as String,
            amountCents: (row['total_cents'] as num?)?.toInt() ?? 0,
            transactionCount: (row['transaction_count'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();
  }

  @override
  Future<List<DailyTotal>> getDailyTotals(DateTime from, DateTime to) async {
    final rows = await _db.rawQuery(
      '''
      SELECT transaction_date,
             COALESCE(SUM(CASE WHEN type = 'INCOME' THEN amount_cents ELSE 0 END), 0) AS income_cents,
             COALESCE(SUM(CASE WHEN type = 'EXPENSE' THEN amount_cents ELSE 0 END), 0) AS expense_cents
      FROM transactions
      WHERE transaction_date BETWEEN ? AND ?
      GROUP BY transaction_date
      ORDER BY transaction_date
    ''',
      [AppDates.iso(from), AppDates.iso(to)],
    );
    return rows
        .map(
          (row) => DailyTotal(
            date: AppDates.parseIso(row['transaction_date'] as String),
            incomeCents: (row['income_cents'] as num?)?.toInt() ?? 0,
            expenseCents: (row['expense_cents'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();
  }

  @override
  Future<List<String>> getCategories() async {
    final rows = await _db.rawQuery(
      'SELECT DISTINCT category FROM transactions ORDER BY category COLLATE NOCASE',
    );
    return rows.map((row) => row['category'] as String).toList();
  }

  @override
  Future<List<FinanceTransaction>> findAll() => _findByRange();

  @override
  Future<List<FinanceTransaction>> findByDate(DateTime date) =>
      _findByRange(from: date, to: date);

  @override
  Future<List<FinanceTransaction>> findBetween(DateTime from, DateTime to) =>
      _findByRange(from: from, to: to);

  @override
  Future<List<FinanceTransaction>> findBetweenType(
    DateTime from,
    DateTime to,
    TransactionType type,
  ) => _findByRange(from: from, to: to, type: type);

  Future<List<FinanceTransaction>> _findByRange({
    DateTime? from,
    DateTime? to,
    TransactionType? type,
  }) async {
    final conditions = <String>[];
    final args = <Object?>[];
    if (from != null || to != null) {
      conditions.add('transaction_date BETWEEN ? AND ?');
      args
        ..add(AppDates.iso(from ?? DateTime(0, 1, 1)))
        ..add(AppDates.iso(to ?? DateTime(9999, 12, 31)));
    }
    if (type != null) {
      conditions.add('type = ?');
      args.add(type.dbValue);
    }
    final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
    final rows = await _db.rawQuery('''
      SELECT id, type, amount_cents, category, location, note,
             transaction_date, created_at, version
      FROM transactions
      $where
      ORDER BY transaction_date DESC, created_at DESC
    ''', args);
    return rows.map(_rowToTransaction).toList();
  }

  FinanceTransaction _rowToTransaction(Map<String, Object?> row) {
    return FinanceTransaction(
      id: (row['id'] as num).toInt(),
      type: TransactionType.fromDatabase(row['type'] as String),
      amountCents: (row['amount_cents'] as num).toInt(),
      category: row['category'] as String,
      location: row['location'] as String? ?? '',
      note: row['note'] as String? ?? '',
      date: AppDates.parseIso(row['transaction_date'] as String),
      createdAt: _parseInstant(row['created_at'] as String),
      version: (row['version'] as num).toInt(),
    );
  }

  static DateTime _parseInstant(String value) {
    final trimmed = value.replaceAllMapped(
      RegExp(r'\.(\d{7,})'),
      (match) => '.${match.group(1)!.substring(0, 6)}',
    );
    return DateTime.parse(trimmed);
  }
}
