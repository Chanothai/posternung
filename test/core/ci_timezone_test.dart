// INF-56 — pins the clock every test in this suite runs under.
//
// CI sets `TZ: Asia/Bangkok` on the test step (`.github/workflows/ci.yml`), the
// same zone as the developer machines and the app's users. Date tests that
// tell local time from UTC only mean something when the offset is non-zero:
// under UTC they passed with `toUtc()` swapped in for `toLocal()` (SCR-09 app
// critic round 2, N3). If this test fails, the suite is running in another
// zone and those tests prove less than they claim: run
// `TZ=Asia/Bangkok flutter test`, or restore the env on CI.
//
// A deliberate `TZ=UTC` re-run for time-related mutation checks
// (project-gotchas §3) fails this one test. That is expected: read which
// tests failed, not just the exit code.

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the suite runs at UTC+7 (Asia/Bangkok), the zone CI pins', () {
    // Asia/Bangkok has had no DST since 1920, so the offset is fixed.
    expect(DateTime(2026, 1, 15).timeZoneOffset, const Duration(hours: 7));
    expect(DateTime(2026, 7, 15).timeZoneOffset, const Duration(hours: 7));
  });
}
