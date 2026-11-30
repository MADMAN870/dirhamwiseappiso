import 'dart:convert';
import 'dart:io';

import 'package:dirhamwise/data/models.dart';
import 'package:dirhamwise/data/sqlite_finance_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('creates an empty schema and indexes on first open', () async {
    final directory = await Directory.systemTemp.createTemp('dirhamwise_repo');
    SqliteFinanceRepository? repository;
    Database? db;
    try {
      repository = await SqliteFinanceRepository.open(
        databasesPath: directory.path,
      );

      expect(await repository.findAll(), isEmpty);
      expect(await repository.getOpeningBalanceCents(), 0);
      expect(await repository.getCurrentBalanceCents(), 0);
      expect(
        File(p.join(directory.path, 'dirhamwise_backup.json')).existsSync(),
        isFalse,
      );

      db = await openDatabase(p.join(directory.path, 'finance.db'));
      final columns = await db.rawQuery('PRAGMA table_info(transactions)');
      expect(columns.map((column) => column['name']), contains('version'));
      final indexes = await db.rawQuery("PRAGMA index_list('transactions')");
      expect(
        indexes.map((index) => index['name']),
        containsAll(['idx_transactions_date', 'idx_transactions_type_date']),
      );
    } finally {
      await db?.close();
      await repository?.close();
      directory.deleteSync(recursive: true);
    }
  });

  test(
    'migrates a legacy transactions table without a version column',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'dirhamwise_legacy',
      );
      SqliteFinanceRepository? repository;
      try {
        final path = p.join(directory.path, 'finance.db');
        final legacy = await openDatabase(path);
        await legacy.execute('''
        CREATE TABLE transactions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          type TEXT NOT NULL,
          amount_cents INTEGER NOT NULL,
          category TEXT NOT NULL,
          location TEXT NOT NULL DEFAULT '',
          note TEXT NOT NULL DEFAULT '',
          transaction_date TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
        await legacy.insert('transactions', {
          'type': 'INCOME',
          'amount_cents': 1000,
          'category': 'Salary',
          'location': '',
          'note': '',
          'transaction_date': '2026-01-01',
          'created_at': '2026-01-01T00:00:00Z',
        });
        await legacy.close();

        repository = await SqliteFinanceRepository.open(
          databasesPath: directory.path,
        );
        expect((await repository.findAll()).single.version, 1);
      } finally {
        await repository?.close();
        directory.deleteSync(recursive: true);
      }
    },
  );

  test('creates a private backup after successful mutations', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dirhamwise_backup',
    );
    SqliteFinanceRepository? repository;
    try {
      repository = await SqliteFinanceRepository.open(
        databasesPath: directory.path,
      );
      final backup = File(p.join(directory.path, 'dirhamwise_backup.json'));
      expect(backup.existsSync(), isFalse);

      final stale = FinanceTransaction(
        id: 999,
        type: TransactionType.expense,
        amountCents: 100,
        category: 'Stale',
        date: DateTime(2026, 1, 1),
        createdAt: DateTime.utc(2026, 1, 1, 12),
        version: 1,
      );
      expect(() => repository!.update(stale), throwsStateError);
      expect(() => repository!.delete(999, 1), throwsStateError);
      expect(backup.existsSync(), isFalse);

      await repository.setOpeningBalanceCents(3200);
      expect(backup.existsSync(), isTrue);
      var decoded = _readBackup(backup);
      expect(decoded['formatVersion'], 1);
      expect(DateTime.parse(decoded['createdAt'] as String).isUtc, isTrue);
      expect(decoded['openingBalanceCents'], 3200);
      expect(decoded['transactions'], isEmpty);

      final transaction = FinanceTransaction(
        type: TransactionType.income,
        amountCents: 12500,
        category: 'Salary',
        location: 'Office',
        note: 'January',
        date: DateTime(2026, 1, 2),
        createdAt: DateTime.utc(2026, 1, 2, 10, 30),
      );
      final id = await repository.create(transaction);
      decoded = _readBackup(backup);
      final rows = decoded['transactions'] as List<dynamic>;
      expect(rows, hasLength(1));
      final row = rows.single as Map<String, dynamic>;
      expect(row.keys.toSet(), <String>{
        'id',
        'type',
        'amount_cents',
        'category',
        'location',
        'note',
        'transaction_date',
        'created_at',
        'version',
      });
      expect(row['id'], id);
      expect(row['type'], 'INCOME');
      expect(row['amount_cents'], 12500);
      expect(row['category'], 'Salary');
      expect(row['location'], 'Office');
      expect(row['note'], 'January');
      expect(row['transaction_date'], '2026-01-02');
      expect(row['created_at'], '2026-01-02T10:30:00.000Z');
      expect(row['version'], 1);

      await repository.update(
        transaction.copyWith(id: id, version: 1, amountCents: 20000),
      );
      decoded = _readBackup(backup);
      final updated =
          (decoded['transactions'] as List<dynamic>).single
              as Map<String, dynamic>;
      expect(updated['amount_cents'], 20000);
      expect(updated['version'], 2);
    } finally {
      await repository?.close();
      directory.deleteSync(recursive: true);
    }
  });

  test('backup reflects deletions and clearing', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dirhamwise_backup_clear',
    );
    SqliteFinanceRepository? repository;
    try {
      repository = await SqliteFinanceRepository.open(
        databasesPath: directory.path,
      );
      final backup = File(p.join(directory.path, 'dirhamwise_backup.json'));
      await repository.setOpeningBalanceCents(500);
      final firstId = await repository.create(
        FinanceTransaction(
          type: TransactionType.expense,
          amountCents: 1000,
          category: 'Food',
          date: DateTime(2026, 2, 1),
        ),
      );
      final secondId = await repository.create(
        FinanceTransaction(
          type: TransactionType.income,
          amountCents: 2000,
          category: 'Salary',
          date: DateTime(2026, 2, 2),
        ),
      );
      expect(
        (_readBackup(backup)['transactions'] as List<dynamic>),
        hasLength(2),
      );

      await repository.delete(secondId, 1);
      var decoded = _readBackup(backup);
      final remaining =
          (decoded['transactions'] as List<dynamic>).single
              as Map<String, dynamic>;
      expect(remaining['id'], firstId);
      expect(decoded['openingBalanceCents'], 500);

      await repository.clearTransactions();
      decoded = _readBackup(backup);
      expect(decoded['transactions'], isEmpty);
      expect(decoded['openingBalanceCents'], 500);

      await repository.setOpeningBalanceCents(0);
      decoded = _readBackup(backup);
      expect(decoded['transactions'], isEmpty);
      expect(decoded['openingBalanceCents'], 0);
    } finally {
      await repository?.close();
      directory.deleteSync(recursive: true);
    }
  });

  test('keeps individual historical days separate after reopening', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dirhamwise_history',
    );
    SqliteFinanceRepository? repository;
    try {
      repository = await SqliteFinanceRepository.open(
        databasesPath: directory.path,
      );
      final firstDate = DateTime(2024, 11, 12);
      final nextDate = DateTime(2024, 11, 13);
      await repository.create(
        FinanceTransaction(
          type: TransactionType.expense,
          amountCents: 1000,
          category: 'Food',
          date: firstDate,
          createdAt: DateTime.utc(2024, 11, 12, 9),
        ),
      );
      await repository.create(
        FinanceTransaction(
          type: TransactionType.income,
          amountCents: 2000,
          category: 'Salary',
          date: firstDate,
          createdAt: DateTime.utc(2024, 11, 12, 10),
        ),
      );
      await repository.create(
        FinanceTransaction(
          type: TransactionType.expense,
          amountCents: 500,
          category: 'Cinema',
          date: nextDate,
          createdAt: DateTime.utc(2024, 11, 13, 9),
        ),
      );

      final beforeRestart = await repository.findByDate(firstDate);
      expect(
        beforeRestart.map((item) => item.category),
        containsAll(['Food', 'Salary']),
      );
      expect(
        beforeRestart.map((item) => item.category),
        isNot(contains('Cinema')),
      );
      expect((await repository.findByDate(nextDate)).single.category, 'Cinema');

      await repository.close();
      repository = null;
      repository = await SqliteFinanceRepository.open(
        databasesPath: directory.path,
      );
      final afterRestart = await repository.findByDate(firstDate);
      expect(afterRestart, hasLength(2));
      expect(
        afterRestart.map((item) => item.category),
        containsAll(['Food', 'Salary']),
      );
      expect(
        afterRestart.map((item) => item.category),
        isNot(contains('Cinema')),
      );
    } finally {
      await repository?.close();
      directory.deleteSync(recursive: true);
    }
  });
}

Map<String, dynamic> _readBackup(File backup) =>
    jsonDecode(backup.readAsStringSync()) as Map<String, dynamic>;
