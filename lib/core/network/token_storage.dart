import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists the `posternung-backend` JWT session (access + refresh tokens)
/// in the platform keychain/keystore via `flutter_secure_storage`.
///
/// Written by **every** sign-in path — Google, email/password, and phone all
/// exchange their Firebase ID token at `/auth/firebase` and land here. Since
/// ADR-0021 D1 this session is also the only thing `sessionProvider` counts as
/// being signed in, so an empty store means signed out no matter what Firebase
/// thinks. `ApiClient` reads the access token here to authorize backend calls.
class TokenStorage {
  TokenStorage(this._storage);

  final FlutterSecureStorage _storage;

  static const _accessTokenKey = 'backend_access_token';
  static const _refreshTokenKey = 'backend_refresh_token';

  /// Production code writes through [TokenSessionGuard], never this: the
  /// annotation makes the analyzer refuse a direct call from another file.
  @visibleForTesting
  Future<void> save({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<String?> readAccessToken() => _storage.read(key: _accessTokenKey);

  Future<String?> readRefreshToken() => _storage.read(key: _refreshTokenKey);

  /// Both deletes are always attempted: a failure on the access token must
  /// not leave the long-lived refresh token behind. A failure still throws.
  /// Same rule as [save].
  @visibleForTesting
  Future<void> clear() async {
    try {
      await _storage.delete(key: _accessTokenKey);
    } finally {
      await _storage.delete(key: _refreshTokenKey);
    }
  }
}

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => TokenStorage(const FlutterSecureStorage()),
);

/// Which session the stored pair belongs to, so that a call which began before
/// a sign-out or a new sign-in cannot write over, or delete, what came after.
///
/// Every `save`/`clear` in `lib/` goes through here (both are
/// `@visibleForTesting`, so `flutter analyze` rejects a direct call). The writes are queued, and
/// the counters move *before* a write is queued, which leaves no gap between
/// "is this still my session?" and the write: a sign-out that arrives while a
/// pair is being written is queued behind it and removes it.
///
/// An extension with its state on the side, so it applies to any
/// [TokenStorage], test doubles included, over the same instance the
/// interceptor and the session notifier both read from `tokenStorageProvider`.
extension TokenSessionGuard on TokenStorage {
  static final Expando<_SessionState> _states = Expando<_SessionState>();

  _SessionState get _state => _states[this] ??= _SessionState();

  /// Moves on every sign-in and every sign-out.
  int get sessionEpoch => _state.epoch;

  /// Moves on sign-in only.
  int get sessionsStarted => _state.started;

  /// A new sign-in's pair.
  Future<void> startSession({
    required String accessToken,
    required String refreshToken,
  }) {
    _state.epoch++;
    _state.started++;
    return _state.queue(
      () => save(accessToken: accessToken, refreshToken: refreshToken),
    );
  }

  /// A rotated pair for the session that was current at [epoch]. Returns
  /// `false`, writing nothing, when that session is over. A `true` can still
  /// be followed by a queued clear: compare [sessionEpoch] again before using
  /// the token.
  Future<bool> saveRotated(
    int epoch, {
    required String accessToken,
    required String refreshToken,
  }) => _state.queue(() async {
    if (_state.epoch != epoch) return false;
    await save(accessToken: accessToken, refreshToken: refreshToken);
    return true;
  });

  /// Removes the pair and ends the session.
  Future<void> endSession() {
    _state.epoch++;
    return _state.queue(clear);
  }
}

class _SessionState {
  int epoch = 0;
  int started = 0;
  Future<void> _tail = Future<void>.value();

  Future<T> queue<T>(Future<T> Function() write) {
    final Future<T> result = _tail.then((_) => write());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
