// SCR-08 AC-8/AC-13, `security-baseline` §2/§4 — source scan over
// `lib/features/payment/`. A text scan, not an AST check (same limits as
// `error_message_safety_test.dart`): it proves the named regressions stay out,
// not that no account can ever reach a log by some other route.
//
// Closed-world: every token below is banned in the WHOLE feature, and a
// canary proves the scan still sees files (an empty directory would pass
// every check for free).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _feature = 'lib/features/payment';

List<File> _sources() => Directory(_feature)
    .listSync(recursive: true)
    .whereType<File>()
    .where(
      (f) =>
          f.path.endsWith('.dart') &&
          !f.path.endsWith('.g.dart') &&
          !f.path.endsWith('.freezed.dart'),
    )
    .toList();

String _code(File f) => f
    .readAsStringSync()
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'//[^\n]*'), '');

void main() {
  test('canary: the scan sees the feature (all three layers)', () {
    final paths = _sources().map((f) => f.path).toList();
    expect(paths.length, greaterThan(15));
    expect(paths.any((p) => p.contains('/data/')), isTrue);
    expect(paths.any((p) => p.contains('/domain/')), isTrue);
    expect(paths.any((p) => p.contains('/presentation/')), isTrue);
  });

  test('nothing in the feature logs: no logDebugDetail, debugDetail, '
      'debugPrint, print, developer.log, log(', () {
    final banned = RegExp(
      r'logDebugDetail|debugDetail|debugPrint\s*\(|(?<![\w.])print\s*\(|'
      r'developer\.log|dart:developer|(?<![\w.])log\s*\(',
    );
    final hits = <String>[
      for (final f in _sources())
        if (banned.hasMatch(_code(f))) f.path,
    ];
    expect(hits, isEmpty, reason: 'the account must never reach a log: $hits');
  });

  test('nothing in the feature persists: no prefs, secure storage, hive, '
      'sqflite, path_provider, dart:io, token storage', () {
    const banned = [
      'package:shared_preferences',
      'package:flutter_secure_storage',
      'package:hive',
      'package:sqflite',
      'package:path_provider',
      'dart:io',
      'token_storage.dart',
    ];
    final hits = <String>[
      for (final f in _sources())
        for (final b in banned)
          if (_code(f).contains(b)) '${f.path}: $b',
    ];
    expect(hits, isEmpty, reason: 'AC-13: the account is memory-only: $hits');
  });

  test('nothing reads the device clock or makes a stopwatch of its own except '
      'the one factory provider (AC-3/AC-5)', () {
    final hits = <String>[
      for (final f in _sources())
        if (RegExp(r'DateTime\.now|(?<!\w)Stopwatch\s*\(').hasMatch(_code(f)) &&
            !f.path.endsWith('payment_providers.dart'))
          f.path,
    ];
    expect(hits, isEmpty);
  });

  test('payment_providers.dart: the stopwatch factory is the only '
      '`Stopwatch(` and there is no DateTime.now', () {
    final code = _code(
      File('$_feature/presentation/providers/payment_providers.dart'),
    );
    expect(RegExp(r'(?<!\w)Stopwatch\s*\(').allMatches(code), hasLength(1));
    expect(code, isNot(contains('DateTime.now')));
  });

  test('no literal account-shaped value in the feature: no run of 9+ digits '
      'and no bank name — the account comes from the API (BR-P11, AC-11)', () {
    final hits = <String>[
      for (final f in _sources())
        if (RegExp(r'\d{9,}').hasMatch(_code(f)) ||
            RegExp(
              r'ธนาคาร|กสิกร|ไทยพาณิชย์|กรุงไทย|กรุงเทพ|SCB|KBank',
            ).hasMatch(_code(f).replaceAll(RegExp(r"'ธนาคาร'"), '')))
          f.path,
    ];
    expect(hits, isEmpty, reason: '$hits');
  });

  test(
    'the route carries no `extra` and the screen takes only the order id',
    () {
      final screen = _code(
        File('$_feature/presentation/screens/order_payment_screen.dart'),
      );
      expect(screen, isNot(contains('.extra')));
      expect(screen, contains('required this.orderId'));
      expect(
        RegExp(
          r'const OrderPaymentScreen\(\{([^}]*)\}',
        ).firstMatch(screen)!.group(1),
        'required this.orderId, super.key',
      );
    },
  );
}
