/// App-wide date display (`ADR-0035` A8-D4): `17 ธ.ค. 2569` and
/// `17 ธ.ค. 2569 16:11` — day · short Thai month · Buddhist-era year, 24-hour
/// time. Converted to the device's local zone first. Pure Dart, no `intl`
/// (twelve month names don't justify a dependency).
///
/// Display only — a date shown here never decides any status.
library;

const List<String> _thaiMonthsShort = [
  'ม.ค.',
  'ก.พ.',
  'มี.ค.',
  'เม.ย.',
  'พ.ค.',
  'มิ.ย.',
  'ก.ค.',
  'ส.ค.',
  'ก.ย.',
  'ต.ค.',
  'พ.ย.',
  'ธ.ค.',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// `17 ธ.ค. 2569` — local calendar day of [value].
String formatThaiDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day} ${_thaiMonthsShort[local.month - 1]} ${local.year + 543}';
}

/// `17 ธ.ค. 2569 16:11` — local day plus 24-hour `HH:mm`.
String formatThaiDateTime(DateTime value) {
  final local = value.toLocal();
  return '${formatThaiDate(local)} ${_two(local.hour)}:${_two(local.minute)}';
}
