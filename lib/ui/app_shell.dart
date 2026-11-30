import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/finance_repository.dart';
import 'balance_view.dart';
import 'calendar_view.dart';
import 'dashboard_view.dart';
import 'reports_view.dart';
import 'transactions_view.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.repository});

  final FinanceRepository repository;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = 0;
  int _revision = 0;

  static const _items = [
    BottomNavigationBarItem(
      icon: Icon(Icons.dashboard_outlined),
      activeIcon: Icon(Icons.dashboard),
      label: 'Overview',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.receipt_long_outlined),
      activeIcon: Icon(Icons.receipt_long),
      label: 'Transactions',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.calendar_month_outlined),
      activeIcon: Icon(Icons.calendar_month),
      label: 'Calendar',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.bar_chart_outlined),
      activeIcon: Icon(Icons.bar_chart),
      label: 'Reports',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.account_balance_wallet_outlined),
      activeIcon: Icon(Icons.account_balance_wallet),
      label: 'Balance',
    ),
  ];

  void _changed() => setState(() => _revision++);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(widget.repository.createBackup());
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardView(
        repository: widget.repository,
        revision: _revision,
        onChanged: _changed,
      ),
      TransactionsView(
        repository: widget.repository,
        revision: _revision,
        onChanged: _changed,
      ),
      CalendarView(
        repository: widget.repository,
        revision: _revision,
        onChanged: _changed,
      ),
      ReportsView(
        repository: widget.repository,
        revision: _revision,
        onChanged: _changed,
      ),
      BalanceView(
        repository: widget.repository,
        revision: _revision,
        onChanged: _changed,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (index) => setState(() => _index = index),
        backgroundColor: AppColors.surface,
        items: _items,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.muted,
      ),
    );
  }
}
