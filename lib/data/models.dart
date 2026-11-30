enum TransactionType {
  expense('EXPENSE', 'Expense'),
  income('INCOME', 'Income');

  const TransactionType(this.dbValue, this.displayName);

  final String dbValue;
  final String displayName;

  static TransactionType fromDatabase(String value) {
    return switch (value) {
      'EXPENSE' => TransactionType.expense,
      'INCOME' => TransactionType.income,
      _ => throw FormatException('Unknown transaction type: $value'),
    };
  }

  int signedAmount(int amountCents) {
    return this == TransactionType.income ? amountCents : -amountCents;
  }
}

class FinanceTransaction {
  FinanceTransaction({
    this.id = 0,
    required this.type,
    required this.amountCents,
    required String category,
    this.location = '',
    this.note = '',
    required DateTime date,
    DateTime? createdAt,
    this.version = 0,
  })  : category = category.trim(),
        date = DateTime(date.year, date.month, date.day),
        createdAt = createdAt ?? DateTime.now().toUtc() {
    if (id < 0) {
      throw ArgumentError.value(id, 'id', 'must not be negative');
    }
    if (version < 0) {
      throw ArgumentError.value(version, 'version', 'must not be negative');
    }
    if (id > 0 && version == 0) {
      throw ArgumentError.value(version, 'version', 'must be positive for saved transactions');
    }
    if (amountCents <= 0) {
      throw ArgumentError.value(amountCents, 'amountCents', 'must be greater than zero');
    }
    if (this.category.isEmpty || this.category.length > 60) {
      throw ArgumentError.value(this.category, 'category', 'must be 1-60 characters');
    }
    if (location.length > 120) {
      throw ArgumentError.value(location, 'location', 'must be at most 120 characters');
    }
    if (note.length > 500) {
      throw ArgumentError.value(note, 'note', 'must be at most 500 characters');
    }
  }

  final int id;
  final TransactionType type;
  final int amountCents;
  final String category;
  final String location;
  final String note;
  final DateTime date;
  final DateTime createdAt;
  final int version;

  bool get isSaved => id > 0;

  FinanceTransaction copyWith({
    int? id,
    TransactionType? type,
    int? amountCents,
    String? category,
    String? location,
    String? note,
    DateTime? date,
    DateTime? createdAt,
    int? version,
  }) {
    return FinanceTransaction(
      id: id ?? this.id,
      type: type ?? this.type,
      amountCents: amountCents ?? this.amountCents,
      category: category ?? this.category,
      location: location ?? this.location,
      note: note ?? this.note,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      version: version ?? this.version,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is FinanceTransaction &&
        other.id == id &&
        other.type == type &&
        other.amountCents == amountCents &&
        other.category == category &&
        other.location == location &&
        other.note == note &&
        other.date == date &&
        other.createdAt == createdAt &&
        other.version == version;
  }

  @override
  int get hashCode => Object.hash(
        id,
        type,
        amountCents,
        category,
        location,
        note,
        date,
        createdAt,
        version,
      );
}

class CategoryTotal {
  const CategoryTotal({
    required this.category,
    required this.amountCents,
    required this.transactionCount,
  });

  final String category;
  final int amountCents;
  final int transactionCount;
}

class DailyTotal {
  const DailyTotal({
    required this.date,
    required this.incomeCents,
    required this.expenseCents,
  });

  final DateTime date;
  final int incomeCents;
  final int expenseCents;
}

class PeriodSummary {
  const PeriodSummary({
    required this.openingBalanceCents,
    required this.incomeCents,
    required this.expenseCents,
    required this.currentBalanceCents,
  });

  final int openingBalanceCents;
  final int incomeCents;
  final int expenseCents;
  final int currentBalanceCents;

  int get netCents => incomeCents - expenseCents;

  int averageDailyExpenseCents(int days) {
    if (days <= 0) return 0;
    return expenseCents ~/ days;
  }
}
