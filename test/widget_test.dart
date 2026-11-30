import 'package:dirhamwise/data/in_memory_finance_repository.dart';
import 'package:dirhamwise/data/models.dart';
import 'package:dirhamwise/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DirhamWise dashboard loads sample data', (tester) async {
    final repository = InMemoryFinanceRepository(
      openingBalanceCents: 100000,
      transactions: [
        FinanceTransaction(
          type: TransactionType.income,
          amountCents: 500000,
          category: 'Salary',
          location: 'Office',
          note: 'September',
          date: DateTime(DateTime.now().year, DateTime.now().month, 1),
        ),
      ],
    );

    await tester.pumpWidget(DirhamWiseApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Overview'), findsWidgets);
    expect(find.text('Your financial snapshot at a glance'), findsOneWidget);
    expect(find.text('CURRENT BALANCE'), findsOneWidget);
    expect(find.text('INCOME THIS MONTH'), findsOneWidget);
    expect(find.text('EXPENSES THIS MONTH'), findsOneWidget);
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.text('Add income'), findsOneWidget);
    expect(find.text('6,000.00 DH'), findsWidgets);
  });
}
