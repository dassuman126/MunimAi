import 'package:intl/intl.dart';

class Formatters {
  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrDecimals = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static String currency(double amount, {bool showDecimals = false}) {
    if (showDecimals && amount % 1 != 0) {
      return _inrDecimals.format(amount);
    }
    return _inr.format(amount);
  }

  static String compactCurrency(double amount) {
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (abs >= 10000000) {
      return '$sign₹${(abs / 10000000).toStringAsFixed(2)}Cr';
    } else if (abs >= 100000) {
      return '$sign₹${(abs / 100000).toStringAsFixed(2)}L';
    } else if (abs >= 1000) {
      return '$sign₹${(abs / 1000).toStringAsFixed(1)}K';
    }
    return '$sign₹${abs.toStringAsFixed(0)}';
  }

  static String monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  static String monthLabel(DateTime date) => DateFormat('MMM yyyy').format(date);

  static String shortDate(DateTime date) => DateFormat('dd MMM').format(date);

  static String fullDate(DateTime date) => DateFormat('dd MMM yyyy').format(date);

  static String timeOnly(DateTime date) => DateFormat('hh:mm a').format(date);
}
