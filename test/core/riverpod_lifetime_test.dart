// INF-56 — two Riverpod lifetime rules that were broken more than once,
// lifted from "someone has to remember" into a test.
//
// Rule 1 (closed-world): every *stateful* provider declared in `lib/`
// (`NotifierProvider`, `AsyncNotifierProvider`, `StreamNotifierProvider`,
// `FutureProvider`, `StreamProvider`) is `.autoDispose`, unless it is listed in
// [_keepAliveAllowlist] with a written reason. Plain `Provider` (DI wiring and
// derived values) is out of scope. Riverpod 3 does not make providers
// auto-disposing by default (`riverpod-3.3.2/.../notifier/orphan.dart:86`), and
// a missing `.autoDispose` went unnoticed three times: SCR-07 F1/F6 (a stale
// `OrderCreated` came back on the next purchase) and SCR-09 High-1 (user B saw
// user A's orders in the same process). Evidence: `project-gotchas` §5.
//
// Rule 2: in a notifier whose provider is `.autoDispose`, every `state = …`
// that runs after an `await` in the same `async` method needs a `ref.mounted`
// check between the most recent `await` (or `catch`/`finally`) and the
// assignment. Adding `.autoDispose` turns every unchecked `state = await …`
// into an `UnmountedRefException` (SCR-09 app critic round 2, N1). Exceptions
// go in [_unmountedAssignmentAllowlist], each pointing at a registered gap.
//
// The allowlists are closed-world too: an entry that no longer matches
// anything fails the test, so they cannot quietly go stale.
//
// 🔴 This is a text scan, not an AST check (same style as
// `error_message_safety_test.dart`). Its limits, on purpose:
// - it reads declarations shaped `final … xProvider = KindProvider…(`. A
//   provider built some other way is not seen. The canaries at the bottom
//   prove the scanner still finds known declarations, so a broken pattern
//   fails instead of passing on an empty list.
// - Rule 2 is text order, not control flow. A `ref.mounted` on another branch
//   between the `await` and the assignment counts as a check.
// - it does not judge whether an allowlist reason is *right*. A reviewer does.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Stateful providers that are deliberately *not* `.autoDispose`.
/// Key = provider name, value = why it should outlive its screens.
/// Adding an entry here is a decision: write why the provider must not be
/// disposed, and why keeping it does not carry one user's data to the next.
const Map<String, String> _keepAliveAllowlist = {
  'sessionExpiryProvider':
      'app-lifetime counter of session-expiry events (core/network); holds no '
      'user data',
  'authStateChangesProvider':
      'the Firebase auth stream itself; it is the session source, so it lives '
      'as long as the app',
  'authViewModelProvider': 'sign-in button state (`void`); holds no user data',
  'backendSessionProvider':
      'the backend session source of truth (ADR-0021); sign-out resets it, '
      'and every per-user provider must depend on it, not the reverse',
  'otpFlowProvider':
      'flow state that must survive GoRouter.refresh(); cleared by '
      'OtpFlowObserver on pop (ADR-0018 Amendment 2)',
  'checkoutFlowProvider':
      'must outlive the poster screen so a late reserve response is '
      'reconciled (ADR-0037 A5-D5); cleared by CheckoutFlowObserver on pop and '
      'on sign-out (A7-D3), so it carries no buyer data to the next user',
  'reservationCountdownProvider':
      'derived from checkoutFlowProvider; reads Duration.zero once that flow '
      'is cleared',
  'homePostersProvider':
      'public catalogue, same for every user; kept for instant back-navigation',
  'onboardingControllerProvider': 'onboarding step index; holds no user data',
  'posterDetailViewModelProvider':
      'public poster detail per id (.family). Not per-user data, but entries '
      'are never freed: memory grows with posters viewed (BL-195)',
};

/// `<file basename>#<method>` → why that method may assign `state` after an
/// `await` without `ref.mounted`. Every entry must point at a registered gap.
const Map<String, String> _unmountedAssignmentAllowlist = {};

const Set<String> _statefulKinds = {
  'NotifierProvider',
  'AsyncNotifierProvider',
  'StreamNotifierProvider',
  'FutureProvider',
  'StreamProvider',
};

/// `final [Type] name = Kind[.autoDispose][.family]…` across line breaks.
final RegExp _declaration = RegExp(
  r'final\s+(?:[\w<>?, ]+\s+)?(\w+)\s*=\s*(\w*Provider)\s*((?:\.\s*(?:autoDispose|family)\s*)*)',
);

/// `Kind…<NotifierClass, …>(NotifierClass.new` — links an autoDispose
/// provider to the notifier class whose methods rule 2 scans.
final RegExp _notifierCtor = RegExp(r'\(\s*(\w+)\.new\b');

final RegExp _stateAssignment = RegExp(r'(?<![\w.])state\s*=(?!=)');
final RegExp _await = RegExp(r'\bawait\b');
final RegExp _branchStart = RegExp(r'\bcatch\s*\(|\bfinally\s*\{');
final RegExp _asyncBody = RegExp(r'\basync\s*\{');

class _Decl {
  _Decl(this.name, this.kind, this.mods, this.file, this.ctorClass);
  final String name;
  final String kind;
  final String mods;
  final String file;
  final String? ctorClass;
  bool get isAutoDispose => mods.contains('autoDispose');
}

String _stripComments(String src) => src
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'//[^\n]*'), '');

List<File> _libDartFiles() =>
    Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (f) =>
              f.path.endsWith('.dart') &&
              !f.path.endsWith('.g.dart') &&
              !f.path.endsWith('.freezed.dart'),
        )
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

List<_Decl> _scanDeclarations(Map<String, String> sources) {
  final out = <_Decl>[];
  sources.forEach((path, src) {
    for (final m in _declaration.allMatches(src)) {
      final kind = m.group(2)!;
      if (!_statefulKinds.contains(kind) && kind != 'Provider') continue;
      final tail = src.substring(m.end, (m.end + 200).clamp(0, src.length));
      out.add(
        _Decl(
          m.group(1)!,
          kind,
          m.group(3)!.replaceAll(RegExp(r'\s'), ''),
          path,
          _notifierCtor.firstMatch(tail)?.group(1),
        ),
      );
    }
  });
  return out;
}

/// Body of the class [name] (text between its braces), or null.
String? _classBody(String src, String name) {
  final m = RegExp('class\\s+$name\\b[^{]*\\{').firstMatch(src);
  if (m == null) return null;
  final end = _matchingBrace(src, m.end - 1);
  return end == null ? null : src.substring(m.end, end);
}

int? _matchingBrace(String src, int open) {
  var depth = 0;
  for (var i = open; i < src.length; i++) {
    final c = src[i];
    if (c == '{') depth++;
    if (c == '}') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return null;
}

/// Unchecked `state =` assignments in [classBody], keyed by method name.
Map<String, int> _uncheckedAssignments(String classBody) {
  final out = <String, int>{};
  for (final m in _asyncBody.allMatches(classBody)) {
    final open = m.end - 1;
    final close = _matchingBrace(classBody, open);
    if (close == null) continue;
    final body = classBody.substring(open, close);
    final before = classBody.substring(0, m.start);
    final sig = before.substring(
      [
            before.lastIndexOf(';'),
            before.lastIndexOf('}'),
            before.lastIndexOf('{'),
          ].reduce((a, b) => a > b ? a : b) +
          1,
    );
    final method = RegExp(r'(\w+)\s*\(').firstMatch(sig)?.group(1) ?? '?';

    for (final a in _stateAssignment.allMatches(body)) {
      final stmtEnd = body.indexOf(';', a.end);
      final stmt = body.substring(a.start, stmtEnd < 0 ? body.length : stmtEnd);
      if (_await.hasMatch(stmt)) {
        // `state = await …` — the assignment itself runs after the await.
        out[method] = (out[method] ?? 0) + 1;
        continue;
      }
      final prefix = body.substring(0, a.start);
      final lastAwait = _await
          .allMatches(prefix)
          .map((x) => x.end)
          .fold(-1, (p, e) => e > p ? e : p);
      if (lastAwait < 0) continue; // nothing awaited before it
      final lastBranch = _branchStart
          .allMatches(prefix)
          .map((x) => x.end)
          .fold(-1, (p, e) => e > p ? e : p);
      final from = lastAwait > lastBranch ? lastAwait : lastBranch;
      if (!prefix.substring(from).contains('ref.mounted')) {
        out[method] = (out[method] ?? 0) + 1;
      }
    }
  }
  return out;
}

void main() {
  late Map<String, String> sources;
  late List<_Decl> decls;

  setUpAll(() {
    final files = _libDartFiles();
    expect(files, isNotEmpty, reason: 'run from the package root');
    sources = {
      for (final f in files) f.path: _stripComments(f.readAsStringSync()),
    };
    decls = _scanDeclarations(sources);
  });

  group('rule 1 — stateful providers are autoDispose (closed-world)', () {
    test(
      'every stateful provider is .autoDispose or allowlisted with a reason',
      () {
        final offenders = [
          for (final d in decls)
            if (_statefulKinds.contains(d.kind) &&
                !d.isAutoDispose &&
                !_keepAliveAllowlist.containsKey(d.name))
              '${d.name} (${d.kind}${d.mods}) in ${d.file}',
        ];
        expect(
          offenders,
          isEmpty,
          reason:
              'Declare it with `.autoDispose`, '
              'or add it to _keepAliveAllowlist with why it must outlive its '
              'screens and why that does not leak one user\'s data to the next '
              '(project-gotchas §5).',
        );
      },
    );

    test(
      'every allowlist entry is a real, non-autoDispose stateful provider',
      () {
        final keptAlive = {
          for (final d in decls)
            if (_statefulKinds.contains(d.kind) && !d.isAutoDispose) d.name,
        };
        final stale = _keepAliveAllowlist.keys
            .where((k) => !keptAlive.contains(k))
            .toList();
        expect(
          stale,
          isEmpty,
          reason:
              'Remove these from _keepAliveAllowlist: they are gone, renamed, '
              'or already autoDispose.',
        );
        for (final e in _keepAliveAllowlist.entries) {
          expect(
            e.value.trim().length,
            greaterThan(20),
            reason: '${e.key}: reason',
          );
        }
      },
    );
  });

  group('rule 2 — autoDispose notifiers check ref.mounted after await', () {
    Map<String, int> violations() {
      final out = <String, int>{};
      for (final d in decls.where(
        (d) => d.isAutoDispose && d.ctorClass != null,
      )) {
        for (final entry in sources.entries) {
          final body = _classBody(entry.value, d.ctorClass!);
          if (body == null) continue;
          final file = entry.key.split(Platform.pathSeparator).last;
          _uncheckedAssignments(body).forEach((method, n) {
            out['$file#$method'] = n;
          });
        }
      }
      return out;
    }

    test('no unchecked state assignment after await, except allowlisted', () {
      final found = violations()
        ..removeWhere((k, _) => _unmountedAssignmentAllowlist.containsKey(k));
      expect(
        found,
        isEmpty,
        reason:
            'Each listed method assigns `state` after an `await` with no '
            '`ref.mounted` check in between. Write '
            '`final next = await …; if (!ref.mounted) return; state = next;` '
            '(project-gotchas §5), and decide where a server-side result goes '
            'if the screen is gone.',
      );
    });

    test('every allowlisted method still violates (no stale entries)', () {
      final found = violations();
      final stale = _unmountedAssignmentAllowlist.keys
          .where((k) => !found.containsKey(k))
          .toList();
      expect(
        stale,
        isEmpty,
        reason: 'Fixed? Remove the entry and close its gap.',
      );
    });
  });

  group('scanner canaries — a broken pattern must fail, not pass empty', () {
    test('finds known declarations of every shape', () {
      final byName = {for (final d in decls) d.name: d};
      // multi-line `NotifierProvider.autoDispose<…>(X.new)` with a typed lhs
      expect(byName['checkoutViewModelProvider']?.isAutoDispose, isTrue);
      expect(
        byName['checkoutViewModelProvider']?.ctorClass,
        'CheckoutViewModel',
      );
      // `.autoDispose.family`
      expect(
        byName['reserveListingViewModelProvider']?.mods,
        '.autoDispose.family',
      );
      // SCR-08: the payment page holds the shop's bank account in memory —
      // both providers must be `.autoDispose.family`, with no allowlist entry
      // (the allowlist above deliberately has none for them), and the view
      // model must be linked to its class so rule 2 scans it.
      expect(
        byName['orderPaymentViewModelProvider']?.mods,
        '.autoDispose.family',
      );
      expect(
        byName['orderPaymentViewModelProvider']?.ctorClass,
        'OrderPaymentViewModel',
      );
      // C2: the claim button's state is a third stateful provider on the page.
      expect(
        byName['orderPaymentClaimViewModelProvider']?.mods,
        '.autoDispose.family',
      );
      expect(
        byName['orderPaymentClaimViewModelProvider']?.ctorClass,
        'OrderPaymentClaimViewModel',
      );
      expect(
        _keepAliveAllowlist.keys,
        isNot(contains('orderPaymentClaimViewModelProvider')),
      );
      expect(byName['paymentCountdownProvider']?.mods, '.autoDispose.family');
      expect(byName['paymentAppForegroundProvider']?.mods, '.autoDispose');
      expect(
        byName['paymentCountdownProvider']?.ctorClass,
        'PaymentCountdownNotifier',
      );
      expect(
        _keepAliveAllowlist.keys,
        isNot(contains('orderPaymentViewModelProvider')),
      );
      expect(
        _keepAliveAllowlist.keys,
        isNot(contains('paymentCountdownProvider')),
      );
      // plain AsyncNotifierProvider (allowlisted)
      expect(byName['authViewModelProvider']?.isAutoDispose, isFalse);
      // plain Provider is seen but out of rule 1's scope
      expect(byName['dioProvider']?.kind, 'Provider');
      expect(decls.length, greaterThan(30));
    });

    test('rule 2 scanner flags the shapes it is meant to flag', () {
      const bad1 = '''
        Future<void> a() async { state = await f(); }
      ''';
      const bad2 = '''
        Future<void> b() async { final x = await f(); state = x; }
      ''';
      const bad3 = '''
        Future<void> c() async {
          try { final x = await f(); if (!ref.mounted) return; state = x; }
          catch (e) { state = e; }
        }
      ''';
      const ok = '''
        Future<void> d() async {
          state = const Loading();
          try { final x = await f(); if (!ref.mounted) return; state = x; }
          catch (e) { if (!ref.mounted) return; state = e; }
        }
        void e() { state = 1; }
        Future<void> g() async { if (state == 1) return; await f(); }
      ''';
      expect(_uncheckedAssignments(bad1), {'a': 1});
      expect(_uncheckedAssignments(bad2), {'b': 1});
      expect(_uncheckedAssignments(bad3), {'c': 1});
      expect(_uncheckedAssignments(ok), isEmpty);
    });
  });
}
