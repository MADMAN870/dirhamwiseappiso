import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/finance_repository.dart';
import '../data/models.dart';
import 'transaction_dialog.dart';
import 'widgets.dart';

class CalendarView extends StatefulWidget {
  const CalendarView({
    super.key,
    required this.repository,
    required this.revision,
    required this.onChanged,
  });

  final FinanceRepository repository;
  final int revision;
  final VoidCallback onChanged;

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  static const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  late DateTime _month;
  late DateTime _selected;
  List<FinanceTransaction> _calendarTransactions = const [];
  List<FinanceTransaction> _dayTransactions = const [];
  List<CategoryTotal> _dayCategories = const [];

  @override
  void initState() {
    super.initState();
    final today = AppDates.day(DateTime.now());
    _month = AppDates.firstOfMonth(today);
    _selected = today;
    _load();
  }

  @override
  void didUpdateWidget(covariant CalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  DateTime get _gridStart => AppDates.mondayOf(AppDates.firstOfMonth(_month));

  Future<void> _load() async {
    final start = _gridStart;
    final end = AppDates.addDays(start, 41);
    final calendar = await widget.repository.findBetween(start, end);
    final selected = await widget.repository.findByDate(_selected);
    final categories = await widget.repository.getCategoryTotals(
      _selected,
      _selected,
      TransactionType.expense,
    );
    if (!mounted) return;
    setState(() {
      _calendarTransactions = calendar;
      _dayTransactions = selected;
      _dayCategories = categories;
    });
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selected = AppDates.firstOfMonth(_month);
    });
    _load();
  }

  void _selectDay(DateTime date) {
    setState(() {
      _selected = AppDates.day(date);
      if (date.month != _month.month || date.year != _month.year) {
        _month = AppDates.firstOfMonth(date);
      }
    });
    _load();
  }

  Future<void> _pickDate() async {
    final first = DateTime(2000);
    final last = DateTime(2100, 12, 31);
    final initial = _selected.isBefore(first)
        ? first
        : _selected.isAfter(last)
        ? last
        : _selected;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) _selectDay(picked);
  }

  Future<void> _openEditor(TransactionType type) async {
    await showTransactionEditor(
      context: context,
      repository: widget.repository,
      initialType: type,
      initialDate: _selected,
      onSaved: widget.onChanged,
    );
  }

  Future<void> _confirmDelete(FinanceTransaction transaction) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete transaction'),
        content: Text(
          'Delete this ${transaction.type.displayName.toLowerCase()} of '
          '${Money.format(transaction.amountCents)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.delete(transaction.id, transaction.version);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    var spent = 0;
    var received = 0;
    for (final transaction in _dayTransactions) {
      if (transaction.type == TransactionType.expense) {
        spent += transaction.amountCents;
      } else {
        received += transaction.amountCents;
      }
    }
    final net = received - spent;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            PageHeader(
              title: 'Calendar',
              subtitle: 'Plan and review your money by day',
              actions: [
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: const Text('Jump to date'),
                ),
                FilledButton.icon(
                  onPressed: () => _openEditor(TransactionType.expense),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add expense'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openEditor(TransactionType.income),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add income'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            MonthNavigator(
              label: AppDates.month(_month),
              onPrevious: () => _changeMonth(-1),
              onNext: () => _changeMonth(1),
            ),
            const SizedBox(height: 16),
            Panel(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      for (final weekday in weekdays)
                        Expanded(
                          child: Center(
                            child: Text(
                              weekday,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 7,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 0.72,
                    children: [
                      for (var index = 0; index < 42; index++)
                        _dayCell(AppDates.addDays(_gridStart, index)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Panel(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeading(
                    '${AppDates.display(_selected)} at a glance',
                    uppercase: false,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _DayStat(
                          title: 'Expenses',
                          value: Money.format(spent),
                          accent: AppColors.negative,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DayStat(
                          title: 'Income',
                          value: Money.format(received),
                          accent: AppColors.positive,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DayStat(
                          title: 'Net',
                          value: Money.format(net),
                          accent: net < 0
                              ? AppColors.negative
                              : AppColors.positive,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Panel(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeading(
                    'Transactions on ${AppDates.display(_selected)}',
                    uppercase: false,
                    trailing: Text(
                      '${_dayTransactions.length} '
                      '${_dayTransactions.length == 1 ? 'transaction' : 'transactions'}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  if (_dayTransactions.isEmpty)
                    const EmptyState(
                      title: 'No movements recorded',
                      message: 'Choose a day and add an income or expense.',
                      icon: Icons.event_note_outlined,
                    )
                  else
                    ..._dayTransactions.map(
                      (transaction) => _DayTransactionTile(
                        transaction: transaction,
                        onTap: () => _edit(transaction),
                        onDelete: () => _confirmDelete(transaction),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Panel(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeading(
                    'Expenses by category on ${AppDates.display(_selected)}',
                    uppercase: false,
                    trailing: Text(
                      Money.format(spent),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  if (_dayCategories.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'No expenses recorded on this day.',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    )
                  else
                    ..._dayCategories.map(
                      (total) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                total.category,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.title,
                                ),
                              ),
                            ),
                            Text(
                              '${total.transactionCount} × ${Money.format(total.amountCents)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.negative,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayCell(DateTime date) {
    final inMonth = date.month == _month.month && date.year == _month.year;
    final selected = AppDates.sameDay(date, _selected);
    var expense = 0;
    var count = 0;
    for (final transaction in _calendarTransactions) {
      if (!AppDates.sameDay(transaction.date, date)) continue;
      count++;
      if (transaction.type == TransactionType.expense) {
        expense += transaction.amountCents;
      }
    }

    return Semantics(
      label: 'Select ${AppDates.display(date)}',
      child: Opacity(
        opacity: inMonth ? 1 : 0.48,
        child: InkWell(
          key: ValueKey('day-${AppDates.iso(date)}'),
          onTap: () => _selectDay(date),
          borderRadius: BorderRadius.circular(9),
          child: Container(
            margin: const EdgeInsets.all(2),
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.calendarSelected
                  : AppColors.calendarCell,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.calendarBorder,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  date.day.toString(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.primary : AppColors.section,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  child: Text(
                    expense == 0 ? '—' : Money.formatPlain(expense),
                    style: const TextStyle(
                      fontSize: 8,
                      color: AppColors.negative,
                    ),
                  ),
                ),
                Text(
                  count == 0
                      ? ''
                      : '$count ${count == 1 ? 'movement' : 'movements'}',
                  style: const TextStyle(fontSize: 7, color: AppColors.muted),
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _edit(FinanceTransaction transaction) async {
    await showTransactionEditor(
      context: context,
      repository: widget.repository,
      initialType: transaction.type,
      initialDate: transaction.date,
      transaction: transaction,
      onSaved: widget.onChanged,
    );
  }
}

class _DayStat extends StatelessWidget {
  const _DayStat({
    required this.title,
    required this.value,
    required this.accent,
  });

  final String title;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.secondarySoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(), style: AppTextStyles.caption),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTextStyles.money.copyWith(fontSize: 14, color: accent),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayTransactionTile extends StatelessWidget {
  const _DayTransactionTile({
    required this.transaction,
    this.onTap,
    this.onDelete,
  });

  final FinanceTransaction transaction;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final color = isIncome ? AppColors.positive : AppColors.negative;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: isIncome
                        ? const Color(0xFFE8F7F3)
                        : AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isIncome
                        ? Icons.south_west_rounded
                        : Icons.north_east_rounded,
                    size: 18,
                    color: color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transaction.category,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.title,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        transaction.type.displayName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${isIncome ? '+' : '−'}${Money.format(transaction.amountCents)}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (onDelete != null)
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    color: AppColors.danger,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _DayDetailLine(
              label: 'Location',
              value: transaction.location.trim(),
            ),
            const SizedBox(height: 4),
            _DayDetailLine(label: 'Note', value: transaction.note.trim()),
          ],
        ),
      ),
    );
  }
}

class _DayDetailLine extends StatelessWidget {
  const _DayDetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 58,
          child: Text(
            '$label:',
            style: const TextStyle(fontSize: 10, color: AppColors.muted),
          ),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
