/// Formatting shared by the screens and the claim packet.
library;

import 'package:intl/intl.dart';

final _money = NumberFormat.currency(locale: 'en_US', symbol: r'$');
final _money0 = NumberFormat.currency(
  locale: 'en_US',
  symbol: r'$',
  decimalDigits: 0,
);
final _date = DateFormat('MMM d, y');
final _dateShort = DateFormat('MMM d');
final _dateDay = DateFormat('EEE, MMM d');
final _dateTime = DateFormat('MMM d, y h:mm a');
final _time = DateFormat('h:mm a');

String money(num v) => _money.format(v);
String moneyWhole(num v) => _money0.format(v);
String date(DateTime d) => _date.format(d.toLocal());
String dateShort(DateTime d) => _dateShort.format(d.toLocal());
String dateDay(DateTime d) => _dateDay.format(d.toLocal());
String dateTime(DateTime d) => _dateTime.format(d.toLocal());
String time(DateTime d) => _time.format(d.toLocal());

final _quantity = NumberFormat('#,##0.##', 'en_US');

/// `1`, `2.5`, `11,872`: grouped, no trailing zeros.
String quantity(num v) => _quantity.format(v);

String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// `43.07812, -109.98123`
String latLon(double lat, double lon) =>
    '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}';

/// First and last characters of a hash: `3fa9c1...e0d2`.
String shortHash(String h) =>
    h.length <= 16 ? h : '${h.substring(0, 8)}…${h.substring(h.length - 6)}';

/// `2.4 MB`
String fileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

/// "3 hours ago", "2 days ago"
String ago(DateTime then, DateTime now) {
  final d = now.difference(then);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${plural(d.inMinutes, 'minute')} ago';
  if (d.inDays < 1) return '${plural(d.inHours, 'hour')} ago';
  return '${plural(d.inDays, 'day')} ago';
}
