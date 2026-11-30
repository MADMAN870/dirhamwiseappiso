import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'core/theme.dart';
import 'data/finance_repository.dart';
import 'data/in_memory_finance_repository.dart';
import 'data/sqlite_finance_repository.dart';
import 'ui/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final repository = await SqliteFinanceRepository.open();
  await repository.createBackup();
  runApp(DirhamWiseApp(repository: repository));
}

class DirhamWiseApp extends StatelessWidget {
  const DirhamWiseApp({super.key, this.repository});

  final FinanceRepository? repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'DirhamWise',
      theme: AppTheme.data,
      home: AppShell(repository: repository ?? InMemoryFinanceRepository()),
    );
  }
}
