import 'package:intl/intl.dart';

final NumberFormat _currencyFormat = NumberFormat.currency(locale: 'en_PK', symbol: 'Rs. ', decimalDigits: 0);
final DateFormat _dateFormat = DateFormat('dd MMM yyyy');
final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');

String formatCurrency(num value) => _currencyFormat.format(value);

final NumberFormat _moneyFormat2 = NumberFormat.currency(locale: 'en_PK', symbol: 'Rs. ', decimalDigits: 2);

/// Like [formatCurrency] but keeps the paisa when the amount has any - used
/// wherever an amount is checked against a cap (e.g. "you can collect at most
/// Rs. 1,500.50"), where rounding to "Rs. 1,501" would mislead.
String formatMoney(num value) {
  final v = value.toDouble();
  return (v - v.roundToDouble()).abs() > 0.004 ? _moneyFormat2.format(v) : _currencyFormat.format(v);
}

/// An amount as plain editable text (no symbol/grouping): 1500 or 1500.50.
String plainAmount(num value) {
  final v = value.toDouble();
  return (v - v.roundToDouble()).abs() > 0.004 ? v.toStringAsFixed(2) : v.round().toString();
}

String formatDate(String? isoDate) {
  if (isoDate == null || isoDate.isEmpty) return '-';
  final parsed = DateTime.tryParse(isoDate);
  if (parsed == null) return isoDate;
  return _dateFormat.format(parsed.toLocal());
}

String formatDateTime(String? isoDate) {
  if (isoDate == null || isoDate.isEmpty) return '-';
  final parsed = DateTime.tryParse(isoDate);
  if (parsed == null) return isoDate;
  return _dateTimeFormat.format(parsed.toLocal());
}

String apiDate(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
