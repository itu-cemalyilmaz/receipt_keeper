import 'package:intl/intl.dart';

/// Locale-keyed cache for `intl` formatters to prevent repeated ICU pattern
/// parsing during list scrolling and widget rebuilds.
abstract final class AppFormatters {
  static final Map<String, DateFormat> _shortDates = {};
  static final Map<String, NumberFormat> _decimalAmounts = {};

  static DateFormat shortDate(String localeName) {
    return _shortDates.putIfAbsent(
      localeName,
      () => DateFormat.yMMMd(localeName),
    );
  }

  static NumberFormat decimalAmount(String localeName) {
    return _decimalAmounts.putIfAbsent(
      localeName,
      () => NumberFormat.decimalPatternDigits(
        locale: localeName,
        decimalDigits: 2,
      ),
    );
  }

  static String formatDate(DateTime date, String localeName) =>
      shortDate(localeName).format(date);

  static String formatAmount(double amount, String localeName) =>
      decimalAmount(localeName).format(amount);
}
