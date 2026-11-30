import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/finance_repository.dart';
import '../data/models.dart';
import 'transaction_dialog.dart';
import 'widgets.dart';

class BalanceView extends StatefulWidget {
  const BalanceView({
    super.key,
    required this.repository,
    required this.revision,
    required this.onChanged,
  });

  final FinanceRepository repository;
  final int revision;
  final VoidCallback onChanged;

  @override
  State<BalanceView> createState() => _BalanceViewState();
}

class _BalanceViewState extends State<BalanceView> {
  final _opening = TextEditingController();
  int _current = 0;
  int _openingCents = 0;
  PeriodSummary? _summary;
  List<FinanceTransaction> _recent = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant BalanceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final current = await widget.repository.getCurrentBalanceCents();
    final opening = await widget.repository.getOpeningBalanceCents();
    final now = DateTime.now();
    final summary = await widget.repository.getSummary(
      AppDates.firstOfMonth(now),
      AppDates.lastOfMonth(now),
    );
    final recent = await widget.repository.findRecent(8);
    if (!mounted) return;
    setState(() {
      _current = current;
      _openingCents = opening;
      _summary = summary;
      _recent = recent;
      _opening.text = Money.formatPlain(opening);
    });
  }

  Future<void> _updateOpening() async {
    setState(() => _error = null);
    final int cents;
    try {
      cents = Money.parseToCents(_opening.text);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
      return;
    }
    if (cents < 0) {
      setState(() => _error = 'Balance cannot be negative');
      return;
    }
    await widget.repository.setOpeningBalanceCents(cents);
    widget.onChanged();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Balance updated\nYour opening balance is now ${Money.format(cents)}',
        ),
      ),
    );
  }

  Future<void> _confirmReset() async {
    final count = (await widget.repository.findAll()).length;
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset balance to 0?'),
        content: Text(
          count == 0
              ? 'This sets your opening balance to 0.00 DH.'
              : 'This deletes all $count transactions and sets your opening '
                  'balance to 0.00 DH. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await widget.repository.clearTransactions();
    await widget.repository.setOpeningBalanceCents(0);
    setState(() => _error = null);
    widget.onChanged();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Balance reset to 0.00 DH'),
      ),
    );
  }

  Future<void> _openEditor(TransactionType type) async {
    await showTransactionEditor(
      context: context,
      repository: widget.repository,
      initialType: type,
      initialDate: DateTime.now(),
      onSaved: widget.onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            const PageHeader(
              title: 'Balance',
              subtitle: 'Set your real wallet balance and keep it current',
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [AppColors.heroStart, AppColors.heroEnd],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'AVAILABLE BALANCE',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    Money.format(_current),
                    style: TextStyle(
                      color: _current < 0 ? AppColors.heroNegative : Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Opening balance ${Money.format(_openingCents)}  •  '
                    'Updated automatically with every movement',
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _openEditor(TransactionType.income),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add money'),
                          style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.heroEnd),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openEditor(TransactionType.expense),
                          icon: const Icon(Icons.remove, size: 16),
                          label: const Text('Record expense'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeading('Opening balance'),
                  const Text(
                    'Set the balance you have before using DirhamWise. It is used as the '
                    'starting point for your current balance.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _opening,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Opening balance (DH)',
                      hintText: '0.00',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 12)),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: _confirmReset,
                        icon: const Icon(Icons.delete_forever_outlined, size: 16),
                        label: const Text('Reset to 0'),
                        style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _updateOpening,
                        child: const Text('Update'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeading('Quick actions'),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openEditor(TransactionType.expense),
                          icon: const Icon(Icons.north_east, size: 16),
                          label: const Text('Record an expense'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openEditor(TransactionType.income),
                          icon: const Icon(Icons.south_west, size: 16),
                          label: const Text('Add money received'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                return GridView.count(
                  crossAxisCount: constraints.maxWidth < 500 ? 1 : 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.2,
                  children: [
                    MetricCard(
                      title: 'Income this month',
                      value: Money.format(summary?.incomeCents ?? 0),
                      detail: 'This month',
                      accent: AppColors.income,
                    ),
                    MetricCard(
                      title: 'Expenses this month',
                      value: Money.format(summary?.expenseCents ?? 0),
                      detail: 'This month',
                      accent: AppColors.expense,
                    ),
                    MetricCard(
                      title: 'Net change',
                      value: Money.format(summary?.netCents ?? 0),
                      detail: 'This month',
                      accent: AppColors.primary,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 22),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: SectionHeading('Recent activity'),
                  ),
                  if (_recent.isEmpty)
                    const EmptyState(
                      title: 'No transactions yet',
                      message: 'Your latest activity will appear here.',
                    )
                  else
                    ..._recent.map((transaction) => TransactionTile(
                          transaction: transaction,
                          compact: true,
                          onTap: () => _edit(transaction),
                        )),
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
