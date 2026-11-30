import 'package:dirhamwise/core/dates.dart';
import 'package:dirhamwise/data/in_memory_finance_repository.dart';
import 'package:dirhamwise/data/models.dart';
import 'package:dirhamwise/ui/calendar_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  DateTime day(int day) =>
      DateTime(DateTime.now().year, DateTime.now().month, day);

  Future<void> pumpCalendar(
    WidgetTester tester,
    InMemoryFinanceRepository repository,
    ValueNotifier<int> revision,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<int>(
          valueListenable: revision,
          builder: (context, value, _) => CalendarView(
            repository: repository,
            revision: value,
            onChanged: () => revision.value++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> selectDay(WidgetTester tester, DateTime date) async {
    await tester.tap(find.byKey(ValueKey('day-${AppDates.iso(date)}')));
    await tester.pumpAndSettle();
  }

  Future<void> scrollToDayDetails(WidgetTester tester) async {
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
  }

  Future<void> scrollToBreakdown(WidgetTester tester) async {
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
  }

  Future<ValueNotifier<int>> pumpWithRevision(
    WidgetTester tester,
    InMemoryFinanceRepository repository,
  ) async {
    final revision = ValueNotifier<int>(0);
    addTearDown(revision.dispose);
    await pumpCalendar(tester, repository, revision);
    return revision;
  }

  testWidgets('shows every individual transaction and totals for one day', (
    tester,
  ) async {
    final date = day(1);
    final nextDay = day(2);
    final created = DateTime.utc(2026, 1, 1, 9);
    final repository = InMemoryFinanceRepository(
      transactions: [
        FinanceTransaction(
          type: TransactionType.expense,
          amountCents: 1000,
          category: 'Food',
          location: 'Market',
          note: 'Lunch',
          date: date,
          createdAt: created,
        ),
        FinanceTransaction(
          type: TransactionType.expense,
          amountCents: 500,
          category: 'Transport',
          location: 'Bus stop',
          note: 'Ticket',
          date: date,
          createdAt: created.add(const Duration(minutes: 1)),
        ),
        FinanceTransaction(
          type: TransactionType.income,
          amountCents: 2000,
          category: 'Salary',
          location: 'Office',
          note: 'Monthly pay',
          date: date,
          createdAt: created.add(const Duration(minutes: 2)),
        ),
        FinanceTransaction(
          type: TransactionType.expense,
          amountCents: 700,
          category: 'Cinema',
          location: 'Theatre',
          note: 'Movie',
          date: nextDay,
          createdAt: created.add(const Duration(minutes: 3)),
        ),
      ],
    );
    await pumpWithRevision(tester, repository);
    await selectDay(tester, date);
    await scrollToDayDetails(tester);

    expect(find.text('EXPENSES'), findsOneWidget);
    expect(find.text('INCOME'), findsOneWidget);
    expect(find.text('NET'), findsOneWidget);
    expect(find.text('15.00 DH'), findsOneWidget);
    expect(find.text('20.00 DH'), findsOneWidget);
    expect(find.text('5.00 DH'), findsOneWidget);

    await scrollToBreakdown(tester);
    expect(find.text('Market'), findsOneWidget);
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Bus stop'), findsOneWidget);
    expect(find.text('Ticket'), findsOneWidget);
    expect(find.text('Office'), findsOneWidget);
    expect(find.text('Monthly pay'), findsOneWidget);
    expect(find.text('Expense'), findsNWidgets(2));
    expect(find.text('Income'), findsOneWidget);

    expect(find.text('Food'), findsNWidgets(2));
    expect(find.text('Transport'), findsNWidgets(2));
    expect(find.text('Salary'), findsOneWidget);
    expect(find.text('Cinema'), findsNothing);
  });

  testWidgets('shows a clear empty state for a day without transactions', (
    tester,
  ) async {
    final repository = InMemoryFinanceRepository();
    await pumpWithRevision(tester, repository);
    await selectDay(tester, day(3));
    await scrollToDayDetails(tester);

    expect(find.text('No movements recorded'), findsOneWidget);
    expect(
      find.text('Choose a day and add an income or expense.'),
      findsOneWidget,
    );
    await scrollToBreakdown(tester);
    expect(find.text('No expenses recorded on this day.'), findsOneWidget);
  });

  testWidgets('deleting a historical transaction refreshes the day totals', (
    tester,
  ) async {
    final date = day(1);
    final repository = InMemoryFinanceRepository(
      transactions: [
        FinanceTransaction(
          type: TransactionType.expense,
          amountCents: 1000,
          category: 'Food',
          location: 'Market',
          note: 'Lunch',
          date: date,
          createdAt: DateTime.utc(2026, 1, 1, 9),
        ),
      ],
    );
    await pumpWithRevision(tester, repository);
    await selectDay(tester, date);
    await scrollToDayDetails(tester);
    expect(find.text('10.00 DH'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(await repository.findAll(), isEmpty);
    expect(find.text('No movements recorded'), findsOneWidget);
    expect(find.text('0.00 DH'), findsWidgets);
  });

  testWidgets('adds a transaction to the selected day and refreshes totals', (
    tester,
  ) async {
    final date = day(1);
    final repository = InMemoryFinanceRepository();
    await pumpWithRevision(tester, repository);
    await selectDay(tester, date);

    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '12.50');
    await tester.enterText(fields.at(1), 'Groceries');
    await tester.enterText(fields.at(2), 'Carrefour');
    await tester.enterText(fields.at(3), 'Weekly shop');
    final save = find.byType(FilledButton).last;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    await scrollToDayDetails(tester);

    final saved = await repository.findAll();
    expect(saved, hasLength(1));
    expect(saved.single.date, date);
    expect(saved.single.amountCents, 1250);
    expect(find.text('12.50 DH'), findsOneWidget);
    expect(find.text('Weekly shop'), findsOneWidget);
    await scrollToBreakdown(tester);
    expect(find.text('Groceries'), findsNWidgets(2));
  });
}
