/// Pure Dart — no Flutter imports, like everything in `core/utils/`.
library;

/// mm:ss, hand-formatted — no `intl` in this project. Clamped at 99:59 so a
/// stale/negative span (should never happen — `ReservationCountdownNotifier`
/// already floors at [Duration.zero]) can never render a negative sign.
String formatCountdownMmSs(Duration remaining) {
  final Duration safe = remaining.isNegative ? Duration.zero : remaining;
  final int totalSeconds = safe.inSeconds.clamp(0, 99 * 60 + 59);
  final int minutes = totalSeconds ~/ 60;
  final int seconds = totalSeconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
}
