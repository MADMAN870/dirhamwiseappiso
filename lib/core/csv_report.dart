import '../data/models.dart';
import 'dates.dart';
import 'money.dart';

class CsvReportBuilder {
  const CsvReportBuilder._();

  static String build({
    required List<FinanceTransaction> transactions,
    TransactionType? type,
    required int balanceCents,
  }) {
    final buffer = StringBuffer('Date,Type,Category,Location,Note,Amount (DH)\n');
    var expenseCents = 0;

    for (final transaction in transactions) {
      if (transaction.type == TransactionType.expense) {
        expenseCents += transaction.amountCents;
      }
      if (type != null && transaction.type != type) {
        continue;
      }
      buffer
        ..write(_cell(AppDates.iso(transaction.date)))
        ..write(',')
        ..write(_cell(transaction.type.displayName))
        ..write(',')
        ..write(_cell(transaction.category))
        ..write(',')
        ..write(_cell(transaction.location))
        ..write(',')
        ..write(_cell(transaction.note))
        ..write(',')
        ..write(Money.formatMachine(transaction.amountCents))
        ..writeln();
    }

    buffer.write(_summary('Money used', expenseCents));
    buffer.write(_summary('Money left', balanceCents));
    return buffer.toString();
  }

  static String _summary(String label, int cents) {
    return '"$label",,,,,${Money.formatMachine(cents)}\n';
  }

  static String _cell(String value) {
    var safe = value;
    final firstContent = value.replaceFirst(RegExp(r'^\s+'), '');
    if (firstContent.isNotEmpty && '=+-@'.contains(firstContent[0])) {
      safe = "'$safe";
    }
    safe = safe.replaceAll('"', '""');
    return '"$safe"';
  }
}
