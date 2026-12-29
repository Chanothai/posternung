import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/auth_exception.dart';
import 'package:posternung/core/network/token_storage.dart';
import 'package:posternung/features/auth/data/datasources/backend_auth_data_source.dart';
import 'package:posternung/features/auth/data/models/backend_user.dart';
import 'package:posternung/features/auth/domain/repositories/auth_repository.dart';
import 'package:posternung/features/auth/presentation/auth_error_display.dart';
import 'package:posternung/features/auth/presentation/providers/auth_providers.dart';
import 'package:posternung/features/auth/presentation/providers/backend_session_provider.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockTokenStorage extends Mock implements TokenStorage {}

class MockBackendAuthDataSource extends Mock implements BackendAuthDataSource {}

void main() {
  late MockAuthRepository authRepository;
  late MockTokenStorage storage;
  late MockBackendAuthDataSource backend;

  setUp(() {
    authRepository = MockAuthRepository();
    storage = MockTokenStorage();
    backend = MockBackendAuthDataSource();
    // Signed in to begin with, so "signed out afterwards" can fail.
    when(() => storage.readAccessToken()).thenAnswer((_) async => 'a');
    when(() => backend.getMe('a')).thenAnswer(
      (_) async => BackendUser(
        id: 'u1',
        isVerified: true,
        createdAt: DateTime.utc(2026),
      ),
    );
    // No refresh token stored — these tests are about the Firebase-throws-
    // in-`finally` ordering, not the revoke call; that's covered in
    // backend_session_provider_test.dart's `signOut` group.
    when(() => storage.readRefreshToken()).thenAnswer((_) async => null);
    when(() => storage.clear()).thenAnswer((_) async {});
  });

  ProviderContainer makeContainer() {
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepository),
        tokenStorageProvider.overrideWithValue(storage),
        backendAuthDataSourceProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> signOut(ProviderContainer container) {
    // autoDispose: something has to be listening, as the profile page does.
    container.listen(signOutViewModelProvider, (_, _) {});
    return container.read(signOutViewModelProvider.notifier).signOut();
  }

  group('signOut', () {
    test(
      'clears the backend session when Firebase sign-out succeeds',
      () async {
        when(() => authRepository.signOut()).thenAnswer((_) async {});

        final container = makeContainer();
        expect(await container.read(backendSessionProvider.future), isNotNull);
        await signOut(container);

        verify(() => storage.clear()).called(1);
        expect(container.read(backendSessionProvider).value, isNull);
        expect(container.read(signOutViewModelProvider).hasError, isFalse);
      },
    );

    test('a Firebase sign-out failure still clears the backend session and '
        'leaves no error anywhere — the backend session is the only '
        'definition of signed in (SCR-10 AC-3)', () async {
      when(
        () => authRepository.signOut(),
      ).thenThrow(Exception('firebase unreachable'));

      final container = makeContainer();
      expect(await container.read(backendSessionProvider.future), isNotNull);
      await signOut(container);

      verify(() => storage.clear()).called(1);
      expect(container.read(backendSessionProvider).value, isNull);
      expect(container.read(signOutViewModelProvider).hasError, isFalse);
      expect(container.read(authViewModelProvider).hasError, isFalse);
    });

    test('a clear that fails is reported as sign_out_storage_failed on the '
        'sign-out state only, and the session stays published', () async {
      when(() => authRepository.signOut()).thenAnswer((_) async {});
      when(() => storage.clear()).thenThrow(Exception('keystore'));

      final container = makeContainer();
      await container.read(backendSessionProvider.future);
      await signOut(container);

      final state = container.read(signOutViewModelProvider);
      expect(
        state.error,
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          signOutStorageFailedCode,
        ),
      );
      expect(container.read(backendSessionProvider).value, isNotNull);
      expect(container.read(authViewModelProvider).hasError, isFalse);
    });

    test('a second call while one is running is ignored', () async {
      final firebase = Completer<void>();
      when(() => authRepository.signOut()).thenAnswer((_) => firebase.future);

      final container = makeContainer();
      await container.read(backendSessionProvider.future);
      final first = signOut(container);
      final second = signOut(container);
      firebase.complete();
      await Future.wait([first, second]);

      verify(() => authRepository.signOut()).called(1);
      verify(() => storage.clear()).called(1);
    });
  });
}
