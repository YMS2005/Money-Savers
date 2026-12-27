/// Where the currency symbol sits relative to the number.
enum CurrencyPosition { before, after }

/// App-wide money formatting. Every amount in the UI goes through here so the
/// user can pick any currency from settings without touching the screens.
class MoneyFormat {
  static const String defaultSymbol = '\$';
  static const CurrencyPosition defaultPosition = CurrencyPosition.before;

  static String _symbol = defaultSymbol;
  static CurrencyPosition _position = defaultPosition;

  static String get symbol => _symbol;
  static CurrencyPosition get position => _position;

  static void configure({
    required String symbol,
    required CurrencyPosition position,
  }) {
    _symbol = symbol.trim().isEmpty ? defaultSymbol : symbol.trim();
    _position = position;
  }

  static void reset() {
    _symbol = defaultSymbol;
    _position = defaultPosition;
  }

  /// `$12.34` or `12.34 £`, depending on the configured position.
  static String format(num value, {int decimals = 2}) {
    final number = value.toDouble().toStringAsFixed(decimals);
    return _position == CurrencyPosition.before
        ? '$_symbol$number'
        : '$number $_symbol';
  }

  /// Parses a user-typed amount, tolerating commas and a pasted symbol.
  static double? parse(String? raw) {
    if (raw == null) return null;
    var text = raw.trim().replaceAll(',', '');
    if (text.isEmpty) return null;
    if (_symbol.isNotEmpty) {
      text = text.replaceAll(_symbol.trim(), '').trim();
    }
    return double.tryParse(text);
  }

  static CurrencyPosition positionFromName(String? name) =>
      name == 'after' ? CurrencyPosition.after : CurrencyPosition.before;

  static String positionName(CurrencyPosition position) =>
      position == CurrencyPosition.after ? 'after' : 'before';
}
