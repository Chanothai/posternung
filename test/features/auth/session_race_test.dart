// SCR-10 AC-3 — a sign-out (or a new sign-in) while some older call is still on
// the wire. The real `TokenStorage`, `AuthInterceptor` and notifiers run; only
// the keychain, the two HTTP transports and the backend data source are fakes.

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/config/environment.dart';
import 'package:posternung/core/config/environment_provider.dart';
import 'package:posternung/core/error/auth_exception.dart';
import 'package:posternung/core/network/api_client.dart';
import 'package:posternung/core/network/auth_interceptor.dart';
import 'package:posternung/core/network/session_expiry.dart';
import 'package:posternung/core/network/token_storage.dart';
import 'package:posternung/features/auth/data/datasources/backend_auth_data_source.dart';
import 'package:posternung/features/auth/data/datasources/email_password_sign_in_data_source.dart';
import 'package:posternung/features/auth/data/models/backend_user.dart';
import 'package:posternung/features/auth/data/models/token_response.dart';
import 'package:posternung/features/auth/domain/repositories/auth_repository.dart';
import 'package:posternung/features/auth/presentation/providers/auth_providers.dart';
import 'package:posternung/features/auth/presentation/providers/backend_session_provider.dart';

const _access = 'backend_access_token';
const _refresh = 'backend_refresh_token';

class _Keychain extends Mock implements FlutterSecureStorage {}

class _Adapter extends Mock implements HttpClientAdapter {}

class _Backend extends Mock implements BackendAuthDataSource {}

class _Repo extends Mock implements AuthRepository {}

class _EmailSignIn extends Mock implements EmailPasswordSignInDataSource {}

ResponseBody _json(Map<String, dynamic> data, int status) =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

ResponseBody _rotated() =>
    _json({'access_token': 'A2', 'refresh_token': 'R2'}, 200);

/// Lets what is already under way finish; for asserting nothing *more* happens.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

/// Waits for something that must happen, however slow the first run is.
Future<void> _until(bool Function() happened) async {
  final watch = Stopwatch()..start();
  while (!happened()) {
    if (watch.elapsed > const Duration(seconds: 5)) {
      fail('timed out waiting');
    }
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
}

void main() {
  late Map<String, String> disk;
  late _Keychain keychain;
  late _Adapter mainAdapter;
  late _Adapter sideAdapter;
  late _Backend backend;
  late _Repo repo;
  late _EmailSignIn email;

  /// Set to hold the next write of the access token open.
  Completer<void>? accessWriteGate;

  /// What `/auth/refresh` answers, when the test lets it.
  late Completer<ResponseBody> refreshAnswer;

  /// Everything sent over the interceptor's bare client.
  late List<RequestOptions> sideCalls;

  setUpAll(() => registerFallbackValue(RequestOptions(path: '/')));

  setUp(() {
    disk = {_access: 'A1', _refresh: 'R1'};
    accessWriteGate = null;
    refreshAnswer = Completer<ResponseBody>();
    sideCalls = [];
    keychain = _Keychain();
    mainAdapter = _Adapter();
    sideAdapter = _Adapter();
    backend = _Backend();
    repo = _Repo();
    email = _EmailSignIn();

    when(
      () => keychain.read(key: any(named: 'key')),
    ).thenAnswer((i) async => disk[i.namedArguments[#key]]);
    when(
      () => keychain.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((i) async {
      final String key = i.namedArguments[#key] as String;
      final Completer<void>? gate = accessWriteGate;
      if (key == _access && gate != null) {
        accessWriteGate = null;
        await gate.future;
      }
      disk[key] = i.namedArguments[#value] as String;
    });
    when(() => keychain.delete(key: any(named: 'key'))).thenAnswer((i) async {
      disk.remove(i.namedArguments[#key]);
    });

    when(
      () => mainAdapter.fetch(any(), any(), any()),
    ).thenAnswer((_) async => _json({'error_code': 'X'}, 401));
    when(() => sideAdapter.fetch(any(), any(), any())).thenAnswer((i) async {
      final RequestOptions options = i.positionalArguments[0] as RequestOptions;
      sideCalls.add(options);
      if (options.path == '/api/v1/auth/refresh') return refreshAnswer.future;
      return _json({'ok': true}, 200);
    });

    when(() => repo.signOut()).thenAnswer((_) async {});
    when(() => backend.logout(any())).thenAnswer((_) async {});
    when(() => backend.getMe(any())).thenAnswer(
      (i) async => BackendUser(
        id: (i.positionalArguments[0] as String).startsWith('B')
            ? 'new-user'
            : 'old-user',
        isVerified: true,
        createdAt: DateTime.utc(2026),
      ),
    );
    when(
      () => email.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => 'firebase-id');
    when(() => backend.firebaseLogin(any())).thenAnswer(
      (_) async => const TokenResponse(accessToken: 'B1', refreshToken: 'BR1'),
    );
  });

  ProviderContainer makeContainer() {
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        tokenStorageProvider.overrideWithValue(TokenStorage(keychain)),
        backendAuthDataSourceProvider.overrideWithValue(backend),
        emailPasswordSignInDataSourceProvider.overrideWithValue(email),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// A client wired the way `dioProvider` wires it: same storage instance as
  /// the notifier, expiry reported to `sessionExpiryProvider`.
  Dio client(ProviderContainer container) {
    const base = 'https://api.test';
    return Dio(BaseOptions(baseUrl: base))
      ..httpClientAdapter = mainAdapter
      ..interceptors.add(
        AuthInterceptor(
          storage: container.read(tokenStorageProvider),
          refreshClient: Dio(BaseOptions(baseUrl: base))
            ..httpClientAdapter = sideAdapter,
          refreshPath: '/api/v1/auth/refresh',
          onSessionExpired: () =>
              container.read(sessionExpiryProvider.notifier).markExpired(),
        ),
      );
  }

  Future<ProviderContainer> signedIn() async {
    final container = makeContainer();
    expect(await container.read(backendSessionProvider.future), isNotNull);
    return container;
  }

  Future<void> signOut(ProviderContainer container) {
    container.listen(signOutViewModelProvider, (_, _) {});
    return container.read(signOutViewModelProvider.notifier).signOut();
  }

  Future<void> signIn(ProviderContainer container) => container
      .read(backendSessionProvider.notifier)
      .signInWithEmailPassword(email: 'e', password: 'p');

  /// A request that has 401ed and whose refresh is now waiting.
  Future<Future<Object?>> requestAwaitingRefresh(Dio dio) async {
    final Future<Object?> outcome = dio
        .get<dynamic>('/orders')
        .then<Object?>((r) => r, onError: (Object e) => e);
    await _until(() => sideCalls.isNotEmpty);
    expect(sideCalls.map((c) => c.path), ['/api/v1/auth/refresh']);
    return outcome;
  }

  List<Object?> revokedOverSideClient() => [
    for (final c in sideCalls)
      if (c.path == '/api/v1/auth/logout') (c.data as Map)['refresh_token'],
  ];

  List<String> retries() => [
    for (final c in sideCalls)
      if (c.path == '/orders') c.headers['Authorization'] as String,
  ];

  group('refresh in flight across a sign-out', () {
    test('its pair is never written back, the request is not retried, and the '
        'pair is revoked', () async {
      final container = await signedIn();
      final outcome = await requestAwaitingRefresh(client(container));

      await signOut(container);
      refreshAnswer.complete(_rotated());
      final Object? result = await outcome;
      await _until(() => revokedOverSideClient().isNotEmpty);

      expect(disk, isEmpty);
      expect(retries(), isEmpty);
      expect(
        (result! as DioException).response?.statusCode,
        401,
        reason: 'the caller sees its original failure',
      );
      expect(revokedOverSideClient(), ['R2']);

      final relaunch = makeContainer();
      expect(await relaunch.read(backendSessionProvider.future), isNull);
    });

    test('a revoke that fails is swallowed', () async {
      when(() => sideAdapter.fetch(any(), any(), any())).thenAnswer((i) async {
        final RequestOptions o = i.positionalArguments[0] as RequestOptions;
        sideCalls.add(o);
        if (o.path == '/api/v1/auth/refresh') return refreshAnswer.future;
        return _json({'error_code': 'X'}, 401);
      });
      final container = await signedIn();
      final outcome = await requestAwaitingRefresh(client(container));

      await signOut(container);
      refreshAnswer.complete(_rotated());
      await outcome;
      await _until(() => revokedOverSideClient().isNotEmpty);

      expect(disk, isEmpty);
      expect(revokedOverSideClient(), ['R2']);
    });

    test('sign-out arriving between the two token writes still leaves nothing '
        'behind, and nothing is retried', () async {
      final container = await signedIn();
      final outcome = await requestAwaitingRefresh(client(container));
      final gate = Completer<void>();
      accessWriteGate = gate;

      refreshAnswer.complete(_rotated());
      // The access token write has started and is now held open.
      await _until(() => accessWriteGate == null);
      final storage = container.read(tokenStorageProvider);
      final int before = storage.sessionEpoch;
      final Future<void> leaving = signOut(container);
      await _until(() => storage.sessionEpoch != before);
      gate.complete();
      await leaving;
      await outcome;
      await _until(() => revokedOverSideClient().isNotEmpty);

      expect(disk, isEmpty);
      expect(retries(), isEmpty);
      expect(revokedOverSideClient(), ['R2']);
    });

    for (final int status in [200, 401]) {
      test('followed by a new sign-in, a late $status leaves the new session '
          'alone', () async {
        final container = await signedIn();
        final outcome = await requestAwaitingRefresh(client(container));

        await signOut(container);
        await signIn(container);
        refreshAnswer.complete(status == 200 ? _rotated() : _json({}, 401));
        await outcome;
        await _settle();

        expect(disk, {_access: 'B1', _refresh: 'BR1'});
        expect(container.read(backendSessionProvider).value?.uid, 'new-user');
        expect(container.read(sessionExpiryProvider), 0);
        expect(retries(), isEmpty);
      });
    }

    test('a request sent before the sign-out whose 401 arrives after a new '
        'sign-in is not replayed with the new token', () async {
      final answer = Completer<ResponseBody>();
      final container = await signedIn();
      var sent = false;
      when(() => mainAdapter.fetch(any(), any(), any())).thenAnswer((_) {
        sent = true;
        return answer.future;
      });
      final Future<Object?> outcome = client(container)
          .get<dynamic>('/orders')
          .then<Object?>((r) => r, onError: (Object e) => e);
      await _until(() => sent);

      await signOut(container);
      await signIn(container);
      answer.complete(_json({}, 401));
      await outcome;
      await _settle();

      expect(sideCalls, isEmpty);
      expect(disk, {_access: 'B1', _refresh: 'BR1'});
      expect(container.read(sessionExpiryProvider), 0);
    });
  });

  test('a sign-out still waiting on /auth/logout does not wipe a sign-in that '
      'happened meanwhile', () async {
    final logout = Completer<void>();
    var revoking = false;
    when(() => backend.logout(any())).thenAnswer((_) {
      revoking = true;
      return logout.future;
    });
    final container = await signedIn();

    final Future<void> leaving = signOut(container);
    await _until(() => revoking);
    // The session dies on its own, so the login screen is up.
    container.read(sessionExpiryProvider.notifier).markExpired();
    await signIn(container);
    logout.complete();
    await leaving;

    expect(disk, {_access: 'B1', _refresh: 'BR1'});
    expect(container.read(backendSessionProvider).value?.uid, 'new-user');
  });

  group('startup restore still on the wire when the user signs in', () {
    for (final (String name, TokenResponse? answer) in [
      ('rotates', const TokenResponse(accessToken: 'A2', refreshToken: 'R2')),
      ('is rejected', null),
    ]) {
      test('and its refresh then $name: the new session stays', () async {
        final refresh = Completer<TokenResponse>();
        when(
          () => backend.getMe('A1'),
        ).thenThrow(const AuthException(code: 'unauthorized'));
        var refreshing = false;
        when(() => backend.refresh('R1')).thenAnswer((_) {
          refreshing = true;
          return refresh.future;
        });
        final container = makeContainer();
        container.listen(backendSessionProvider, (_, _) {});
        await _until(() => refreshing);

        await signIn(container);
        if (answer != null) {
          refresh.complete(answer);
        } else {
          refresh.completeError(const AuthException(code: 'unauthorized'));
        }
        await _settle();

        expect(disk, {_access: 'B1', _refresh: 'BR1'});
        expect(container.read(backendSessionProvider).value?.uid, 'new-user');
        if (answer != null) verify(() => backend.logout('R2')).called(1);
      });
    }
  });

  group('startup with no access token', () {
    setUp(() => disk = {_refresh: 'R1'});

    test('removes the orphaned refresh token', () async {
      final container = makeContainer();
      expect(await container.read(backendSessionProvider.future), isNull);
      await _settle();
      expect(disk, isEmpty);
    });

    test('a delete that fails does not fail startup', () async {
      when(
        () => keychain.delete(key: any(named: 'key')),
      ).thenThrow(PlatformException(code: 'keystore'));
      final container = makeContainer();
      expect(await container.read(backendSessionProvider.future), isNull);
      await _settle();
      expect(container.read(backendSessionProvider).hasError, isFalse);
    });

    test('startup does not wait for the delete', () async {
      when(
        () => keychain.delete(key: any(named: 'key')),
      ).thenAnswer((_) => Completer<void>().future);
      final container = makeContainer();
      expect(
        await container
            .read(backendSessionProvider.future)
            .timeout(const Duration(seconds: 1)),
        isNull,
      );
    });
  });

  test('a slow or dead network at startup still keeps both tokens', () async {
    when(
      () => backend.getMe('A1'),
    ).thenThrow(const AuthException(code: 'network_error'));
    final container = makeContainer();
    expect(await container.read(backendSessionProvider.future), isNull);
    await _settle();
    expect(disk, {_access: 'A1', _refresh: 'R1'});
  });

  group('startup whose old /auth/me answers 401 after a new sign-in', () {
    test('does not refresh or revoke the new session', () async {
      final me = Completer<BackendUser>();
      var asked = false;
      when(() => backend.getMe('A1')).thenAnswer((_) {
        asked = true;
        return me.future;
      });
      when(() => backend.refresh(any())).thenAnswer(
        (_) async =>
            const TokenResponse(accessToken: 'X2', refreshToken: 'XR2'),
      );
      final container = makeContainer();
      container.listen(backendSessionProvider, (_, _) {});
      await _until(() => asked);

      await signIn(container);
      me.completeError(const AuthException(code: 'unauthorized'));
      await _settle();

      verifyNever(() => backend.refresh(any()));
      // The new session's token is not even read.
      verifyNever(() => keychain.read(key: _refresh));
      verifyNever(() => backend.logout(any()));
      expect(disk, {_access: 'B1', _refresh: 'BR1'});
      expect(container.read(backendSessionProvider).value?.uid, 'new-user');
    });

    for (final (String name, String? stored) in [
      ('a token', 'R1'),
      ('nothing', null),
    ]) {
      test('arriving while the refresh token is being read, which then finds '
          '$name: storage and the new session are left alone', () async {
        final read = Completer<String?>();
        var reading = false;
        when(() => keychain.read(key: _refresh)).thenAnswer((_) {
          reading = true;
          return read.future;
        });
        when(
          () => backend.getMe('A1'),
        ).thenThrow(const AuthException(code: 'unauthorized'));
        final container = makeContainer();
        container.listen(backendSessionProvider, (_, _) {});
        await _until(() => reading);

        await signIn(container);
        read.complete(stored);
        await _settle();

        verifyNever(() => backend.refresh(any()));
        expect(disk, {_access: 'B1', _refresh: 'BR1'});
        expect(container.read(backendSessionProvider).value?.uid, 'new-user');
      });
    }
  });

  test('a sign-in that lands while sign-out is still reading the refresh '
      'token is not revoked', () async {
    final container = await signedIn();
    final read = Completer<String?>();
    var reading = false;
    when(() => keychain.read(key: _refresh)).thenAnswer((_) {
      reading = true;
      return read.future;
    });

    final Future<void> leaving = signOut(container);
    await _until(() => reading);
    await signIn(container);
    read.complete('BR1');
    await leaving;

    verifyNever(() => backend.logout(any()));
    expect(disk, {_access: 'B1', _refresh: 'BR1'});
  });

  test('a sign-in started while sign-out is clearing: the old sign-out does '
      'not publish signed-out over it', () async {
    final container = await signedIn();
    final gate = Completer<void>();
    var deleting = false;
    when(() => keychain.delete(key: any(named: 'key'))).thenAnswer((i) async {
      deleting = true;
      await gate.future;
      disk.remove(i.namedArguments[#key]);
    });
    final newUser = Completer<BackendUser>();
    when(() => backend.getMe('B1')).thenAnswer((_) => newUser.future);
    final seen = <String?>[];
    container.listen(
      backendSessionProvider,
      (_, next) => seen.add(next.value?.uid),
    );

    final Future<void> leaving = signOut(container);
    await _until(() => deleting);
    final Future<void> arriving = signIn(container);
    await _settle();
    gate.complete();
    await leaving;
    newUser.complete(
      BackendUser(
        id: 'new-user',
        isVerified: true,
        createdAt: DateTime.utc(2026),
      ),
    );
    await arriving;

    expect(seen, ['new-user']);
    expect(disk, {_access: 'B1', _refresh: 'BR1'});
  });

  test(
    'a retry that answers 401 after a new sign-in does not end it',
    () async {
      final retry = Completer<ResponseBody>();
      var retried = false;
      when(() => sideAdapter.fetch(any(), any(), any())).thenAnswer((i) async {
        final RequestOptions options =
            i.positionalArguments[0] as RequestOptions;
        if (options.path == '/api/v1/auth/refresh') return _rotated();
        retried = true;
        return retry.future;
      });
      final container = await signedIn();
      final Future<Object?> outcome = client(container)
          .get<dynamic>('/orders')
          .then<Object?>((r) => r, onError: (Object e) => e);
      await _until(() => retried);

      await signOut(container);
      await signIn(container);
      retry.complete(_json({}, 401));
      await outcome;
      await _settle();

      expect(disk, {_access: 'B1', _refresh: 'BR1'});
      expect(container.read(sessionExpiryProvider), 0);
      expect(container.read(backendSessionProvider).value?.uid, 'new-user');
    },
  );

  test(
    'a late pair that cannot be revoked is logged without the token',
    () async {
      final lines = <String>[];
      final refresh = Completer<TokenResponse>();
      var refreshing = false;
      when(
        () => backend.getMe('A1'),
      ).thenThrow(const AuthException(code: 'unauthorized'));
      when(() => backend.refresh('R1')).thenAnswer((_) {
        refreshing = true;
        return refresh.future;
      });
      when(() => backend.logout('R2')).thenThrow(
        const AuthException(code: 'network_error', debugDetail: 'R2'),
      );
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(TokenStorage(keychain)),
          backendAuthDataSourceProvider.overrideWithValue(backend),
          emailPasswordSignInDataSourceProvider.overrideWithValue(email),
          signOutLogProvider.overrideWithValue(lines.add),
        ],
      );
      addTearDown(container.dispose);
      container.listen(backendSessionProvider, (_, _) {});
      await _until(() => refreshing);

      await signIn(container);
      refresh.complete(
        const TokenResponse(accessToken: 'A2', refreshToken: 'R2'),
      );
      await _until(() => lines.isNotEmpty);

      expect(lines, ['late refresh token not revoked']);
    },
  );

  test('dioProvider hands the interceptor the very storage the notifier '
      'uses', () {
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(TokenStorage(keychain)),
        environmentProvider.overrideWithValue(Environment.sit),
      ],
    );
    addTearDown(container.dispose);

    final interceptor = container
        .read(dioProvider)
        .interceptors
        .whereType<AuthInterceptor>()
        .single;

    expect(
      identical(interceptor.storage, container.read(tokenStorageProvider)),
      isTrue,
    );
    expect(interceptor.logoutPath, '/api/v1/auth/logout');
  });
}
