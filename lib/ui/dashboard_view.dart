import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/finance_repository.dart';
import '../data/models.dart';
import 'charts.dart';
import 'transaction_dialog.dart';
import 'widgets.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({
    super.key,
    required this.repository,
    required this.revision,
    required this.onChanged,
  });

  final FinanceRepository repository;
  final int revision;
  final VoidCallback onChanged;

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  late DateTime _month;
  PeriodSummary? _summary;
  List<FinanceTransaction> _recent = const [];
  List<DailyTotal> _daily = const [];

  @override
  void initState() {
    super.initState();
    _month = AppDates.firstOfMonth(DateTime.now());
    _load();
  }

  @override
  void didUpdateWidget(covariant DashboardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  Future<void> _load() async {
    final from = AppDates.firstOfMonth(_month);
    final to = AppDates.lastOfMonth(_month);
    final summary = await widget.repository.getSummary(from, to);
    final recent = await widget.repository.findRecent(5);
    final daily = await widget.repository.getDailyTotals(from, to);
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _recent = recent;
      _daily = daily;
    });
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
    _load();
  }

  Future<void> _openEditor(TransactionType type, {DateTime? date}) async {
    await showTransactionEditor(
      context: context,
      repository: widget.repository,
      initialType: type,
      initialDate: date ?? DateTime.now(),
      onSaved: widget.onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final days = AppDates.lastOfMonth(_month).day;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            PageHeader(
              title: 'Overview',
              subtitle: 'Your financial snapshot at a glance',
              actions: [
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
                      title: 'Current balance',
                      value: Money.format(summary?.currentBalanceCents ?? 0),
                      detail: 'Across all activity',
                      accent: AppColors.primary,
                      icon: Icons.account_balance_wallet_outlined,
                      valueColor: (summary?.currentBalanceCents ?? 0) < 0
                          ? AppColors.negative
                          : null,
                    ),
                    MetricCard(
                      title: 'Income this month',
                      value: Money.format(summary?.incomeCents ?? 0),
                      detail: 'Money received',
                      accent: AppColors.income,
                      icon: Icons.trending_up,
                    ),
                    MetricCard(
                      title: 'Expenses this month',
                      value: Money.format(summary?.expenseCents ?? 0),
                      detail: 'Money spent',
                      accent: AppColors.expense,
                      icon: Icons.trending_down,
                    ),
                    MetricCard(
                      title: 'Daily average',
                      value: Money.format(
                        (summary?.expenseCents ?? 0) ~/ days,
                      ),
                      detail: 'Expenses per day',
                      accent: AppColors.balanceAccent,
                      icon: Icons.show_chart,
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
                    'Cash flow',
                    trailing: Text(
                      'Income and expenses by day',
                      style: TextStyle(fontSize: 11, color: AppColors.muted.withValues(alpha: 0.8)),
                    ),
                  ),
                  MovementBarChart(points: ChartPoint.daily(_daily, _month, AppDates.lastOfMonth(_month))),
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: SectionHeading(
                      'Recent activity',
                      trailing: Text(
                        'Your latest five movements',
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ),
                  ),
                  if (_recent.isEmpty)
                    const EmptyState(
                      title: 'No transactions yet',
                      message: 'Your latest activity will appear here.',
                    )
                  else
                    ..._recent.map(
                      (transaction) => TransactionTile(
                        transaction: transaction,
                        compact: true,
                        onTap: () => _edit(transaction),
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
