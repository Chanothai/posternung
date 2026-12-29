// SCR-10 — what sign-out's own `auth_signout` lines say. The failures below
// are stuffed with the things that must never reach one of them.
//
// This does not cover the whole debug console: the data layer still logs the
// SDK's message in debug builds, as ADR-0017 D7 has it.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/auth_exception.dart';
import 'package:posternung/core/network/token_storage.dart';
import 'package:posternung/features/auth/data/datasources/backend_auth_data_source.dart';
import 'package:posternung/features/auth/domain/repositories/auth_repository.dart';
import 'package:posternung/features/auth/presentation/providers/auth_providers.dart';
import 'package:posternung/features/auth/presentation/providers/backend_session_provider.dart';

import '../../../../support/in_memory_token_storage.dart';

class _Repo extends Mock implements AuthRepository {}

class _Backend extends Mock implements BackendAuthDataSource {}

const _secrets = [
  'SDK-MESSAGE',
  'reader@example.com',
  'ACCESS-SECRET',
  'REFRESH-SECRET',
];

final String _loaded = _secrets.join(' ');

class _BrokenStorage extends InMemoryTokenStorage {
  _BrokenStorage()
    : super(accessToken: 'ACCESS-SECRET', refreshToken: 'REFRESH-SECRET');

  @override
  Future<String?> readRefreshToken() async =>
      throw PlatformException(code: 'read', message: _loaded);

  @override
  Future<void> clear() async =>
      throw PlatformException(code: 'clear', message: _loaded);
}

void main() {
  for (final (String name, Object firebaseError, String code) in [
    (
      'an AuthException',
      AuthException(code: 'network-request-failed', debugDetail: _loaded),
      'network-request-failed',
    ),
    ('anything else', Exception(_loaded), 'unknown'),
  ]) {
    test('Firebase failing with $name, plus a broken keychain: fixed text and '
        'codes only', () async {
      final repo = _Repo();
      when(() => repo.signOut()).thenThrow(firebaseError);
      final lines = <String>[];
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          tokenStorageProvider.overrideWithValue(_BrokenStorage()),
          backendAuthDataSourceProvider.overrideWithValue(_Backend()),
          signOutLogProvider.overrideWithValue(lines.add),
        ],
      );
      addTearDown(container.dispose);
      container.listen(signOutViewModelProvider, (_, _) {});

      await container.read(signOutViewModelProvider.notifier).signOut();

      expect(lines, [
        'firebase sign-out failed (code=$code); clearing this device anyway',
        'refresh token unreadable; revoke skipped',
        'token clear failed; still signed in',
      ]);
      for (final String secret in _secrets) {
        expect(lines.join('\n'), isNot(contains(secret)));
      }
    });
  }

  // `kDebugMode` is a compile-time constant that is always true under
  // `flutter test`, so the release branch cannot be driven. What can be
  // checked is that the one writer keeps its guard and that no other log call
  // sits on the sign-out path.
  test('the sign-out log writer is guarded by kDebugMode', () {
    final String display = File(
      'lib/features/auth/presentation/auth_error_display.dart',
    ).readAsStringSync();
    expect(
      display,
      matches(
        RegExp(
          r'void logSignOutProblem\(String message\) \{\s*'
          r'if \(kDebugMode\) \{\s*developer\.log\(',
        ),
      ),
    );
    for (final String path in [
      'lib/features/auth/presentation/providers/auth_providers.dart',
      'lib/features/auth/presentation/providers/backend_session_provider.dart',
    ]) {
      expect(
        File(path).readAsStringSync(),
        isNot(matches(RegExp(r'\b(print|debugPrint|developer\.log)\('))),
        reason: path,
      );
    }
  });
}
