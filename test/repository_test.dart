import 'package:dirhamwise/data/finance_repository.dart';
import 'package:dirhamwise/data/in_memory_finance_repository.dart';
import 'package:dirhamwise/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FinanceRepository repository;

  setUp(() async {
    repository = InMemoryFinanceRepository(openingBalanceCents: 100000);
    await repository.create(
      FinanceTransaction(
        type: TransactionType.income,
        amountCents: 500000,
        category: 'Salary',
        date: DateTime(2026, 9, 5),
      ),
    );
    await repository.create(
      FinanceTransaction(
        type: TransactionType.expense,
        amountCents: 12500,
        category: 'Rent',
        date: DateTime(2026, 9, 4),
      ),
    );
    await repository.create(
      FinanceTransaction(
        type: TransactionType.expense,
        amountCents: 2500,
        category: 'Food',
        date: DateTime(2026, 9, 4),
      ),
    );
  });

  test('calculates balances and period summaries', () async {
    expect(await repository.getCurrentBalanceCents(), 585000);
    expect(await repository.getBalanceCentsAt(DateTime(2026, 9, 4)), 85000);

    final summary = await repository.getSummary(
      DateTime(2026, 9, 1),
      DateTime(2026, 9, 30),
    );
    expect(summary.openingBalanceCents, 100000);
    expect(summary.incomeCents, 500000);
    expect(summary.expenseCents, 15000);
    expect(summary.netCents, 485000);
    expect(summary.currentBalanceCents, 585000);
    expect(summary.averageDailyExpenseCents(2), 7500);
  });

  test('updates, deletes and aggregates transactions', () async {
    final all = await repository.findAll();
    final rent = all.firstWhere((item) => item.category == 'Rent');

    await repository.update(rent.copyWith(amountCents: 600000));
    expect(() => repository.update(rent), throwsStateError);

    final expenses = await repository.findBetweenType(
      DateTime(2026, 9, 4),
      DateTime(2026, 9, 5),
      TransactionType.expense,
    );
    expect(expenses.length, 2);

    final totals = await repository.getCategoryTotals(
      DateTime(2026, 9, 1),
      DateTime(2026, 9, 30),
      TransactionType.expense,
    );
    expect(totals.first.category, 'Rent');
    expect(totals.first.amountCents, 600000);

    final daily = await repository.getDailyTotals(
      DateTime(2026, 9, 1),
      DateTime(2026, 9, 30),
    );
    expect(daily.first.expenseCents, 602500);
    expect(daily.last.incomeCents, 500000);

    expect((await repository.getCategories()), contains('Salary'));
    expect((await repository.findByDate(DateTime(2026, 9, 4))).length, 2);

    final updated = (await repository.findAll())
        .firstWhere((item) => item.category == 'Rent');
    await repository.delete(updated.id, updated.version);
    expect(() => repository.delete(updated.id, updated.version), throwsStateError);
    expect((await repository.findAll()).length, 2);
    expect(await repository.getCurrentBalanceCents(), 597500);
  });

  test('clears transactions and resets the opening balance', () async {
    await repository.clearTransactions();
    await repository.setOpeningBalanceCents(0);

    expect(await repository.findAll(), isEmpty);
    expect(await repository.getOpeningBalanceCents(), 0);
    expect(await repository.getCurrentBalanceCents(), 0);
  });
}
