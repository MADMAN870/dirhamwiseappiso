import '../data/models.dart';

abstract class FinanceRepository {
  Future<void> createBackup();

  Future<int> getOpeningBalanceCents();

  Future<void> setOpeningBalanceCents(int cents);

  Future<int> getCurrentBalanceCents();

  Future<int> getBalanceCentsAt(DateTime to);

  Future<PeriodSummary> getSummary(DateTime from, DateTime to);

  Future<int> create(FinanceTransaction transaction);

  Future<void> update(FinanceTransaction transaction);

  Future<void> delete(int id, int version);

  Future<void> clearTransactions();

  Future<List<FinanceTransaction>> findRecent(int limit);

  Future<List<CategoryTotal>> getCategoryTotals(
    DateTime from,
    DateTime to,
    TransactionType type,
  );

  Future<List<DailyTotal>> getDailyTotals(DateTime from, DateTime to);

  Future<List<String>> getCategories();

  Future<List<FinanceTransaction>> findAll();

  Future<List<FinanceTransaction>> findByDate(DateTime date);

  Future<List<FinanceTransaction>> findBetween(DateTime from, DateTime to);

  Future<List<FinanceTransaction>> findBetweenType(
    DateTime from,
    DateTime to,
    TransactionType type,
  );
}
