import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/finance_repository.dart';
import '../data/models.dart';

Future<void> showTransactionEditor({
  required BuildContext context,
  required FinanceRepository repository,
  required TransactionType initialType,
  required DateTime initialDate,
  FinanceTransaction? transaction,
  required VoidCallback onSaved,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (context) => _TransactionEditor(
      repository: repository,
      initialType: initialType,
      initialDate: initialDate,
      transaction: transaction,
      onSaved: onSaved,
    ),
  );
}

class _TransactionEditor extends StatefulWidget {
  const _TransactionEditor({
    required this.repository,
    required this.initialType,
    required this.initialDate,
    required this.onSaved,
    this.transaction,
  });

  final FinanceRepository repository;
  final TransactionType initialType;
  final DateTime initialDate;
  final FinanceTransaction? transaction;
  final VoidCallback onSaved;

  @override
  State<_TransactionEditor> createState() => _TransactionEditorState();
}

class _TransactionEditorState extends State<_TransactionEditor> {
  static const expenseDefaults = [
    'Groceries',
    'Food',
    'Transport',
    'Housing',
    'Utilities',
    'Health',
    'Shopping',
    'Entertainment',
    'Other',
  ];
  static const incomeDefaults = ['Salary', 'Freelance', 'Refund', 'Gift', 'Other income'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _category;
  late final TextEditingController _location;
  late final TextEditingController _note;
  late TransactionType _type;
  late DateTime _date;
  List<String> _expenseCategories = expenseDefaults;
  List<String> _incomeCategories = incomeDefaults;
  String? _error;
  bool _saving = false;

  final _palette = const [
    AppColors.secondarySoft,
    Color(0xFFE8F7F3),
    AppColors.dangerSoft,
    Color(0xFFFFF5E6),
  ];

  @override
  void initState() {
    super.initState();
    final transaction = widget.transaction;
    _type = transaction?.type ?? widget.initialType;
    _date = AppDates.day(transaction?.date ?? widget.initialDate);
    _amount = TextEditingController(
      text: transaction == null ? '' : Money.formatPlain(transaction.amountCents),
    );
    _category = TextEditingController(text: transaction?.category ?? '');
    _location = TextEditingController(text: transaction?.location ?? '');
    _note = TextEditingController(text: transaction?.note ?? '');
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final saved = await widget.repository.getCategories();
    if (!mounted) return;
    setState(() {
      _expenseCategories = _merge(expenseDefaults, saved);
      _incomeCategories = _merge(incomeDefaults, saved);
    });
  }

  List<String> _merge(List<String> defaults, List<String> saved) {
    final result = List<String>.from(defaults);
    for (final category in saved) {
      if (!result.contains(category)) result.add(category);
    }
    return result;
  }

  @override
  void dispose() {
    _amount.dispose();
    _category.dispose();
    _location.dispose();
    _note.dispose();
    super.dispose();
  }

  List<String> get _suggestions =>
      _type == TransactionType.expense ? _expenseCategories : _incomeCategories;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _date = AppDates.day(picked));
    }
  }

  Future<void> _submit() async {
    setState(() => _error = null);

    final int amountCents;
    try {
      amountCents = Money.parsePositiveToCents(_amount.text);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
      return;
    }

    final category = _category.text.trim();
    if (category.isEmpty) {
      setState(() => _error = 'Choose or enter a category');
      return;
    }
    if (category.length > 60) {
      setState(() => _error = 'Category must be 60 characters or fewer');
      return;
    }
    if (_location.text.length > 120) {
      setState(() => _error = 'Location must be 120 characters or fewer');
      return;
    }
    if (_note.text.length > 500) {
      setState(() => _error = 'Note must be 500 characters or fewer');
      return;
    }

    setState(() => _saving = true);
    try {
      final existing = widget.transaction;
      final entry = existing == null
          ? FinanceTransaction(
              type: _type,
              amountCents: amountCents,
              category: category,
              location: _location.text,
              note: _note.text,
              date: _date,
              createdAt: DateTime.now().toUtc(),
            )
          : existing.copyWith(
              type: _type,
              amountCents: amountCents,
              category: category,
              location: _location.text,
              note: _note.text,
              date: _date,
            );
      if (existing == null) {
        await widget.repository.create(entry);
      } else {
        await widget.repository.update(entry);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onSaved();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('StateError: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final isEditing = widget.transaction != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEditing ? 'Edit transaction' : 'Add transaction',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.section),
              ),
              const SizedBox(height: 4),
              const Text(
                'Keep your daily spending and income accurate.',
                style: AppTextStyles.subtitle,
              ),
              const SizedBox(height: 18),
              const Text('Type', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.section)),
              const SizedBox(height: 8),
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(value: TransactionType.expense, label: Text('Expense'), icon: Icon(Icons.north_east)),
                  ButtonSegment(value: TransactionType.income, label: Text('Income'), icon: Icon(Icons.south_west)),
                ],
                selected: {_type},
                onSelectionChanged: (selection) =>
                    setState(() => _type = selection.first),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount (DH)',
                  hintText: '0.00',
                  prefixIcon: Icon(Icons.attach_money),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _category,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  hintText: 'Groceries',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: [
                  for (final category in _suggestions.take(8))
                    ActionChip(
                      label: Text(category, style: const TextStyle(fontSize: 11)),
                      backgroundColor: _palette[_suggestions.indexOf(category) % _palette.length],
                      side: BorderSide.none,
                      onPressed: () => setState(() => _category.text = category),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _location,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'Where did it happen?',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(9),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(AppDates.display(_date)),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _note,
                maxLength: 500,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note',
                  hintText: 'Optional note',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: Text(
                      isEditing ? 'Save changes' : 'Add transaction',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
