class Money {
  static const int maxCents = 100000000000;

  static int parseToCents(String raw) {
    var value = raw
        .replaceAll('٠', '0')
        .replaceAll('١', '1')
        .replaceAll('٢', '2')
        .replaceAll('٣', '3')
        .replaceAll('٤', '4')
        .replaceAll('٥', '5')
        .replaceAll('٦', '6')
        .replaceAll('٧', '7')
        .replaceAll('٨', '8')
        .replaceAll('٩', '9')
        .replaceAll('۰', '0')
        .replaceAll('۱', '1')
        .replaceAll('۲', '2')
        .replaceAll('۳', '3')
        .replaceAll('۴', '4')
        .replaceAll('۵', '5')
        .replaceAll('۶', '6')
        .replaceAll('۷', '7')
        .replaceAll('۸', '8')
        .replaceAll('۹', '9')
        .toUpperCase()
        .replaceAll('MAD', '')
        .replaceAll('DH', '')
        .replaceAll(RegExp(r'\s+'), '');

    if (value.isEmpty) {
      throw const FormatException('Enter an amount');
    }

    final hasComma = value.contains(',');
    final hasDot = value.contains('.');
    if (hasComma && hasDot) {
      final lastComma = value.lastIndexOf(',');
      final lastDot = value.lastIndexOf('.');
      final decimal = lastComma > lastDot ? ',' : '.';
      final thousands = decimal == ',' ? '.' : ',';
      value = value.replaceAll(thousands, '').replaceFirst(decimal, '.');
    } else if (hasComma) {
      final lastComma = value.lastIndexOf(',');
      final trailingDigits = value.length - lastComma - 1;
      if (trailingDigits == 3 && value.indexOf(',') == lastComma) {
        value = value.replaceAll(',', '');
      } else {
        value = value.replaceFirst(',', '.');
      }
    }

    if (RegExp(r'^[+-]?\d+\.\d{3,}$').hasMatch(value)) {
      throw const FormatException('Use a valid amount with at most 2 decimals');
    }

    final match = RegExp(r'^([+-]?)(\d+)(?:\.(\d{1,2}))?$').firstMatch(value);
    if (match == null) {
      throw const FormatException('Use a valid amount');
    }

    final whole = int.parse(match.group(2)!);
    final fraction = match.group(3) ?? '';
    final cents = whole * 100 + (fraction.isEmpty ? 0 : int.parse(fraction.padRight(2, '0')));
    final signed = match.group(1) == '-' ? -cents : cents;
    if (signed.abs() > maxCents) {
      throw const FormatException('Amount is too large');
    }
    return signed;
  }

  static int parsePositiveToCents(String raw) {
    final cents = parseToCents(raw);
    if (cents <= 0) {
      throw const FormatException('Amount must be greater than zero');
    }
    return cents;
  }

  static String format(int cents) => '${formatPlain(cents)} DH';

  static String formatPlain(int cents) => _formatted(cents, grouped: true);

  static String formatMachine(int cents) => _formatted(cents, grouped: false);

  static String _formatted(int cents, {required bool grouped}) {
    final prefix = cents < 0 ? '-' : '';
    final absolute = cents.abs();
    final whole = absolute ~/ 100;
    final fraction = (absolute % 100).toString().padLeft(2, '0');
    final wholeText = whole.toString();
    final groupedWhole = grouped
        ? wholeText.replaceAllMapped(
            RegExp(r'\B(?=(\d{3})+(?!\d))'),
            (match) => ',',
          )
        : wholeText;
    return '$prefix$groupedWhole.$fraction';
  }
}
