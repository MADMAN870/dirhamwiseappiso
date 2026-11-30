import 'package:dirhamwise/core/csv_report.dart';
import 'package:dirhamwise/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

FinanceTransaction transaction(
  TransactionType type,
  int cents,
  String category,
  String location,
  String note,
) {
  return FinanceTransaction(
    type: type,
    amountCents: cents,
    category: category,
    location: location,
    note: note,
    date: DateTime(2026, 9, 1),
    createdAt: DateTime.utc(2026, 9, 1, 12),
  );
}

void main() {
  test('includes only expenses and their total', () {
    final csv = CsvReportBuilder.build(
      transactions: [
        transaction(TransactionType.expense, 1250, 'Food', 'Market', 'Lunch'),
        transaction(TransactionType.expense, 250, 'Transport', 'City', 'Bus'),
        transaction(TransactionType.income, 50000, 'Salary', 'Office', 'September'),
      ],
      type: TransactionType.expense,
      balanceCents: 63100,
    );

    expect(
      csv,
      contains('"2026-09-01","Expense","Food","Market","Lunch",12.50'),
    );
    expect(
      csv,
      contains('"2026-09-01","Expense","Transport","City","Bus",2.50'),
    );
    expect(
      csv,
      endsWith('"Money used",,,,,15.00\n"Money left",,,,,631.00\n'),
    );
    expect(csv, isNot(contains('"Income"')));
  });

  test('money left is the balance at the end date', () {
    final csv = CsvReportBuilder.build(
      transactions: [
        transaction(TransactionType.expense, 1250, 'Food', 'Market', 'Lunch'),
        transaction(TransactionType.income, 50000, 'Salary', 'Office', 'September'),
      ],
      balanceCents: 63100,
    );

    expect(
      csv,
      contains('"2026-09-01","Income","Salary","Office","September",500.00'),
    );
    expect(
      csv,
      endsWith('"Money used",,,,,12.50\n"Money left",,,,,631.00\n'),
    );
  });

  test('guards against CSV injection and escapes quotes', () {
    final csv = CsvReportBuilder.build(
      transactions: [
        transaction(TransactionType.expense, 100, '=SUM(A1)', '', '  -note "q"'),
      ],
      balanceCents: 0,
    );
    expect(csv, contains('"' "'" '=SUM(A1)"'));
    expect(csv, contains('"\'  -note ""q"""'));
  });
}
