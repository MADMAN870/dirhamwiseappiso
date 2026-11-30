import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/finance_repository.dart';
import '../data/models.dart';
import 'transaction_dialog.dart';
import 'widgets.dart';

class TransactionsView extends StatefulWidget {
  const TransactionsView({
    super.key,
    required this.repository,
    required this.revision,
    required this.onChanged,
  });

  final FinanceRepository repository;
  final int revision;
  final VoidCallback onChanged;

  @override
  State<TransactionsView> createState() => _TransactionsViewState();
}

class _TransactionsViewState extends State<TransactionsView> {
  static const periods = ['This month', 'All time', 'This week', 'Today'];
  static const sorts = ['Date', 'Type', 'Category', 'Location', 'Amount', 'Note'];

  final _search = TextEditingController();
  String _typeFilter = 'all';
  String _period = 'This month';
  String _sort = 'Date';
  bool _ascending = false;
  List<FinanceTransaction> _all = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TransactionsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final entries = await widget.repository.findAll();
    if (!mounted) return;
    setState(() => _all = entries);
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
    try {
      await widget.repository.delete(transaction.id, transaction.version);
      widget.onChanged();
    } on Object catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    final message = error.toString().replaceFirst('StateError: ', '');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  List<FinanceTransaction> _visible() {
    final today = AppDates.day(DateTime.now());
    DateTime? from;
    DateTime? to;
    switch (_period) {
      case 'Today':
        from = today;
        to = today;
      case 'This week':
        from = AppDates.mondayOf(today);
        to = AppDates.addDays(from, 6);
      case 'This month':
        from = AppDates.firstOfMonth(today);
        to = AppDates.lastOfMonth(today);
    }

    final query = _search.text.trim().toLowerCase();
    final result = _all.where((transaction) {
      if (from != null &&
          (transaction.date.isBefore(from) || transaction.date.isAfter(to!))) {
        return false;
      }
      if (_typeFilter == 'expense' && transaction.type != TransactionType.expense) {
        return false;
      }
      if (_typeFilter == 'income' && transaction.type != TransactionType.income) {
        return false;
      }
      if (query.isNotEmpty) {
        final haystack = '${transaction.category} ${transaction.location} ${transaction.note}'
            .toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList();

    result.sort((a, b) {
      int comparison;
      switch (_sort) {
        case 'Type':
          comparison = a.type.displayName.compareTo(b.type.displayName);
        case 'Category':
          comparison = a.category.toLowerCase().compareTo(b.category.toLowerCase());
        case 'Location':
          comparison = a.location.toLowerCase().compareTo(b.location.toLowerCase());
        case 'Amount':
          comparison = a.amountCents.compareTo(b.amountCents);
        case 'Note':
          comparison = a.note.toLowerCase().compareTo(b.note.toLowerCase());
        default:
          comparison = a.date.compareTo(b.date);
      }
      if (comparison == 0) {
        comparison = a.createdAt.compareTo(b.createdAt);
      }
      return _ascending ? comparison : -comparison;
    });
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            PageHeader(
              title: 'Transactions',
              subtitle: 'Every movement in one place',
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
            const SizedBox(height: 18),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Search',
                hintText: 'Search category, location or note',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _filterDropdown(
                  value: _typeFilter,
                  items: const {
                    'all': 'All types',
                    'expense': 'Expenses',
                    'income': 'Income',
                  },
                  onChanged: (value) => setState(() => _typeFilter = value!),
                ),
                _filterDropdown(
                  value: _period,
                  items: {for (final period in periods) period: period},
                  onChanged: (value) => setState(() => _period = value!),
                ),
                _filterDropdown(
                  value: _sort,
                  items: {for (final sort in sorts) sort: 'Sort: $sort'},
                  onChanged: (value) => setState(() => _sort = value!),
                ),
                IconButton(
                  onPressed: () => setState(() => _ascending = !_ascending),
                  tooltip: _ascending ? 'Ascending' : 'Descending',
                  icon: Icon(
                    _ascending ? Icons.arrow_upward : Icons.arrow_downward,
                    color: AppColors.primary,
                  ),
                  style: IconButton.styleFrom(backgroundColor: AppColors.secondarySoft),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '${visible.length} ${visible.length == 1 ? 'transaction' : 'transactions'}',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 6),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: visible.isEmpty
                  ? const EmptyState(
                      title: 'No transactions yet',
                      message: 'Add a movement to get started.',
                    )
                  : Column(
                      children: [
                        for (var index = 0; index < visible.length; index++) ...[
                          TransactionTile(
                            transaction: visible[index],
                            onTap: () => _edit(visible[index]),
                            onDelete: () => _confirmDelete(visible[index]),
                          ),
                          if (index != visible.length - 1)
                            const Divider(height: 1, color: AppColors.calendarBorder),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterDropdown({
    required String value,
    required Map<String, String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.secondarySoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButton<String>(
        value: value,
        underline: const SizedBox.shrink(),
        icon: const Icon(Icons.expand_more, size: 16),
        style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
        items: [
          for (final entry in items.entries)
            DropdownMenuItem(value: entry.key, child: Text(entry.value)),
        ],
        onChanged: onChanged,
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
