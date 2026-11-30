import '../core/dates.dart';
import 'finance_repository.dart';
import 'models.dart';

class InMemoryFinanceRepository implements FinanceRepository {
  InMemoryFinanceRepository({
    this.openingBalanceCents = 0,
    Iterable<FinanceTransaction> transactions = const [],
  }) : _transactions = transactions.map((transaction) => transaction).toList() {
    var maxId = 0;
    for (final transaction in _transactions) {
      if (transaction.id > maxId) maxId = transaction.id;
    }
    _nextId = maxId + 1;
    for (var i = 0; i < _transactions.length; i++) {
      final transaction = _transactions[i];
      if (transaction.id == 0) {
        _transactions[i] = transaction.copyWith(id: _nextId++, version: 1);
      }
    }
  }

  int openingBalanceCents;
  final List<FinanceTransaction> _transactions;
  late int _nextId;

  @override
  Future<void> createBackup() async {}

  @override
  Future<int> getOpeningBalanceCents() async => openingBalanceCents;

  @override
  Future<void> setOpeningBalanceCents(int cents) async {
    openingBalanceCents = cents;
  }

  @override
  Future<int> getCurrentBalanceCents() async {
    var balance = openingBalanceCents;
    for (final transaction in _transactions) {
      balance += transaction.type.signedAmount(transaction.amountCents);
    }
    return balance;
  }

  @override
  Future<int> getBalanceCentsAt(DateTime to) async {
    var balance = openingBalanceCents;
    for (final transaction in _transactions) {
      if (!transaction.date.isAfter(to)) {
        balance += transaction.type.signedAmount(transaction.amountCents);
      }
    }
    return balance;
  }

  @override
  Future<PeriodSummary> getSummary(DateTime from, DateTime to) async {
    if (from.isAfter(to)) {
      throw ArgumentError('from must not be after to');
    }
    var income = 0;
    var expenses = 0;
    for (final transaction in _transactions) {
      if (transaction.date.isBefore(from) || transaction.date.isAfter(to)) {
        continue;
      }
      if (transaction.type == TransactionType.income) {
        income += transaction.amountCents;
      } else {
        expenses += transaction.amountCents;
      }
    }
    return PeriodSummary(
      openingBalanceCents: openingBalanceCents,
      incomeCents: income,
      expenseCents: expenses,
      currentBalanceCents: await getCurrentBalanceCents(),
    );
  }

  @override
  Future<int> create(FinanceTransaction transaction) async {
    final id = _nextId++;
    _transactions.add(transaction.copyWith(id: id, version: 1));
    return id;
  }

  @override
  Future<void> update(FinanceTransaction transaction) async {
    final index = _transactions.indexWhere((item) => item.id == transaction.id);
    if (index < 0 || _transactions[index].version != transaction.version) {
      throw StateError(
        'Transaction was changed or removed by another window. Refresh and try again.',
      );
    }
    _transactions[index] = transaction.copyWith(
      version: transaction.version + 1,
    );
  }

  @override
  Future<void> delete(int id, int version) async {
    final index = _transactions.indexWhere((item) => item.id == id);
    if (index < 0 || _transactions[index].version != version) {
      throw StateError(
        'Transaction was changed or removed by another window. Refresh and try again.',
      );
    }
    _transactions.removeAt(index);
  }

  @override
  Future<void> clearTransactions() async {
    _transactions.clear();
    _nextId = 1;
  }

  @override
  Future<List<FinanceTransaction>> findRecent(int limit) async {
    if (limit <= 0) return const [];
    return _sorted().take(limit).toList();
  }

  @override
  Future<List<CategoryTotal>> getCategoryTotals(
    DateTime from,
    DateTime to,
    TransactionType type,
  ) async {
    final totals = <String, CategoryTotal>{};
    for (final transaction in _transactions) {
      if (transaction.type != type ||
          transaction.date.isBefore(from) ||
          transaction.date.isAfter(to)) {
        continue;
      }
      final previous = totals[transaction.category];
      totals[transaction.category] = CategoryTotal(
        category: transaction.category,
        amountCents: (previous?.amountCents ?? 0) + transaction.amountCents,
        transactionCount: (previous?.transactionCount ?? 0) + 1,
      );
    }
    final result = totals.values.toList()
      ..sort((a, b) {
        final byTotal = b.amountCents.compareTo(a.amountCents);
        return byTotal != 0
            ? byTotal
            : a.category.toLowerCase().compareTo(b.category.toLowerCase());
      });
    return result;
  }

  @override
  Future<List<DailyTotal>> getDailyTotals(DateTime from, DateTime to) async {
    final totals = <String, DailyTotal>{};
    for (final transaction in _transactions) {
      if (transaction.date.isBefore(from) || transaction.date.isAfter(to)) {
        continue;
      }
      final key = AppDates.iso(transaction.date);
      final previous =
          totals[key] ??
          DailyTotal(
            date: AppDates.day(transaction.date),
            incomeCents: 0,
            expenseCents: 0,
          );
      totals[key] = DailyTotal(
        date: previous.date,
        incomeCents:
            previous.incomeCents +
            (transaction.type == TransactionType.income
                ? transaction.amountCents
                : 0),
        expenseCents:
            previous.expenseCents +
            (transaction.type == TransactionType.expense
                ? transaction.amountCents
                : 0),
      );
    }
    final result = totals.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  @override
  Future<List<String>> getCategories() async {
    final categories =
        _transactions.map((item) => item.category).toSet().toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return categories;
  }

  @override
  Future<List<FinanceTransaction>> findAll() async => _sorted();

  @override
  Future<List<FinanceTransaction>> findByDate(DateTime date) async {
    return _sorted()
        .where((item) => AppDates.sameDay(item.date, date))
        .toList();
  }

  @override
  Future<List<FinanceTransaction>> findBetween(
    DateTime from,
    DateTime to,
  ) async {
    return _sorted()
        .where((item) => !item.date.isBefore(from) && !item.date.isAfter(to))
        .toList();
  }

  @override
  Future<List<FinanceTransaction>> findBetweenType(
    DateTime from,
    DateTime to,
    TransactionType type,
  ) async {
    return (await findBetween(
      from,
      to,
    )).where((item) => item.type == type).toList();
  }

  List<FinanceTransaction> _sorted() {
    final result = List<FinanceTransaction>.from(_transactions);
    result.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      if (byDate != 0) return byDate;
      return b.createdAt.compareTo(a.createdAt);
    });
    return result;
  }
}
