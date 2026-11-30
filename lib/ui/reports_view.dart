import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/csv_report.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/finance_repository.dart';
import '../data/models.dart';
import 'charts.dart';
import 'widgets.dart';

class ReportsView extends StatefulWidget {
  const ReportsView({
    super.key,
    required this.repository,
    required this.revision,
    required this.onChanged,
  });

  final FinanceRepository repository;
  final int revision;
  final VoidCallback onChanged;

  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  static const presets = ['This month', 'Last month', 'This year', 'Custom'];

  late DateTime _from;
  late DateTime _to;
  String _preset = 'This month';
  PeriodSummary? _summary;
  List<DailyTotal> _daily = const [];
  List<CategoryTotal> _categories = const [];
  List<FinanceTransaction> _transactions = const [];

  @override
  void initState() {
    super.initState();
    final today = AppDates.day(DateTime.now());
    _from = AppDates.firstOfMonth(today);
    _to = today;
    _load();
  }

  @override
  void didUpdateWidget(covariant ReportsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  bool get _isValid => !_from.isAfter(_to);

  void _applyPreset(String preset) {
    final today = AppDates.day(DateTime.now());
    setState(() {
      _preset = preset;
      switch (preset) {
        case 'Last month':
          final previous = DateTime(today.year, today.month - 1);
          _from = AppDates.firstOfMonth(previous);
          _to = AppDates.lastOfMonth(previous);
        case 'This year':
          _from = AppDates.firstOfYear(today);
          _to = today;
        case 'Custom':
          break;
        default:
          _from = AppDates.firstOfMonth(today);
          _to = today;
      }
    });
    _load();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _from = AppDates.day(picked);
      } else {
        _to = AppDates.day(picked);
      }
      _preset = 'Custom';
    });
    _load();
  }

  Future<void> _load() async {
    if (!_isValid) {
      if (!mounted) return;
      setState(() {
        _summary = null;
        _daily = const [];
        _categories = const [];
        _transactions = const [];
      });
      return;
    }
    final summary = await widget.repository.getSummary(_from, _to);
    final daily = await widget.repository.getDailyTotals(_from, _to);
    final categories = await widget.repository.getCategoryTotals(
      _from,
      _to,
      TransactionType.expense,
    );
    final transactions = await widget.repository.findBetween(_from, _to);
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _daily = daily;
      _categories = categories;
      _transactions = transactions;
    });
  }

  Future<void> _export(TransactionType? type) async {
    if (!_isValid) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a valid date range first')),
      );
      return;
    }
    final balance = await widget.repository.getBalanceCentsAt(_to);
    final csv = CsvReportBuilder.build(
      transactions: _transactions,
      type: type,
      balanceCents: balance,
    );
    final directory = await getTemporaryDirectory();
    final prefix = type == TransactionType.expense
        ? 'dirhamwise-expenses'
        : 'dirhamwise';
    final name = '$prefix-${AppDates.iso(_from)}-to-${AppDates.iso(_to)}.csv';
    final file = File(p.join(directory.path, name));
    await file.writeAsString(csv);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv', name: name)],
        subject: 'DirhamWise report',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final invalid = !_isValid;
    final days = invalid ? 0 : AppDates.daysBetween(_from, _to) + 1;
    String value(String text) => invalid ? '—' : text;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            PageHeader(
              title: 'Reports',
              subtitle: 'Understand your spending and income',
              actions: [
                FilledButton.icon(
                  onPressed: () => _export(null),
                  icon: const Icon(Icons.ios_share, size: 18),
                  label: const Text('Export all CSV'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _export(TransactionType.expense),
                  icon: const Icon(Icons.ios_share, size: 18),
                  label: const Text('Export expenses CSV'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Panel(
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _preset,
                    decoration: const InputDecoration(labelText: 'Period'),
                    items: [
                      for (final preset in presets)
                        DropdownMenuItem(value: preset, child: Text(preset)),
                    ],
                    onChanged: (value) => _applyPreset(value!),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _dateButton('From', _from, () => _pickDate(isFrom: true)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _dateButton('To', _to, () => _pickDate(isFrom: false)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    invalid
                        ? 'Choose a valid date range'
                        : 'Showing ${AppDates.short(_from)} – ${AppDates.short(_to)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: invalid ? AppColors.danger : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 620 ? 2 : 4;
                return GridView.count(
                  crossAxisCount: columns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: columns == 2 ? 1.45 : 1.15,
                  children: [
                    MetricCard(
                      title: 'Income',
                      value: value(Money.format(summary?.incomeCents ?? 0)),
                      detail: invalid ? 'Invalid date range' : 'In selected period',
                      accent: AppColors.income,
                    ),
                    MetricCard(
                      title: 'Expenses',
                      value: value(Money.format(summary?.expenseCents ?? 0)),
                      detail: invalid ? 'Invalid date range' : 'In selected period',
                      accent: AppColors.expense,
                    ),
                    MetricCard(
                      title: 'Net change',
                      value: value(Money.format(summary?.netCents ?? 0)),
                      detail: invalid ? 'Invalid date range' : 'Income minus expenses',
                      accent: AppColors.primary,
                    ),
                    MetricCard(
                      title: 'Daily average',
                      value: value(
                        Money.format(summary?.averageDailyExpenseCents(days) ?? 0),
                      ),
                      detail: invalid ? 'Invalid date range' : 'Expenses per day',
                      accent: AppColors.balanceAccent,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 22),
            Panel(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeading(
                    'Daily movement',
                    trailing: const Text(
                      'Income and expenses',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                  ),
                  MovementBarChart(
                    points: ChartPoint.bucketed(_daily, _from, _to),
                  ),
                  const SizedBox(height: 6),
                  const Row(
                    children: [
                      LegendItem(color: AppColors.income, label: 'Income'),
                      SizedBox(width: 16),
                      LegendItem(color: AppColors.expense, label: 'Expenses'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeading('Expenses by category'),
                  CategoryPieChart(totals: _categories),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeading('Category breakdown'),
                  if (_categories.isEmpty)
                    const EmptyState(
                      title: 'No category data for this period',
                      message: 'Your expenses will be grouped here.',
                      icon: Icons.category_outlined,
                    )
                  else
                    ..._categories.map(
                      (total) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                total.category,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              Money.format(total.amountCents),
                              style: const TextStyle(fontSize: 12, color: AppColors.negative),
                            ),
                            const SizedBox(width: 14),
                            SizedBox(
                              width: 54,
                              child: Text(
                                '${total.transactionCount}',
                                textAlign: TextAlign.right,
                                style: const TextStyle(fontSize: 11, color: AppColors.muted),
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

  Widget _dateButton(String label, DateTime date, VoidCallback onTap) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(child: Text(AppDates.display(date))),
              const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
