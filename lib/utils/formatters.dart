import 'package:intl/intl.dart';

final NumberFormat _currencyFormat = NumberFormat.currency(locale: 'en_PK', symbol: 'Rs. ', decimalDigits: 0);
final DateFormat _dateFormat = DateFormat('dd MMM yyyy');
final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');

String formatCurrency(num value) => _currencyFormat.format(value);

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
