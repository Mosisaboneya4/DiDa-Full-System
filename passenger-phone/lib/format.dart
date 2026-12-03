import 'l10n.dart';

String moneyText(dynamic value) {
  final amount = value is num
      ? value.toDouble()
      : double.tryParse('$value') ?? 0;
  return amount.toStringAsFixed(2);
}

DateTime? parseTripDate(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString())?.toLocal();
}

String tripTimeText(dynamic value) {
  final date = parseTripDate(value);
  if (date == null) return tr('recently');
  final now = DateTime.now();
  final sameDay =
      date.year == now.year && date.month == now.month && date.day == now.day;
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  if (sameDay) return '${tr('today')} · $hour:$minute';
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$month/$day · $hour:$minute';
}
