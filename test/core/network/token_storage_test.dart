import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/network/token_storage.dart';

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late _MockSecureStorage secure;

  setUp(() => secure = _MockSecureStorage());

  for (final String failing in [
    'backend_access_token',
    'backend_refresh_token',
  ]) {
    test('clear() attempts both deletes and still throws when deleting '
        '$failing fails', () async {
      when(() => secure.delete(key: any(named: 'key'))).thenAnswer((
        invocation,
      ) async {
        if (invocation.namedArguments[#key] == failing) {
          throw PlatformException(code: 'keystore');
        }
      });

      await expectLater(
        TokenStorage(secure).clear(),
        throwsA(isA<PlatformException>()),
      );

      verify(() => secure.delete(key: 'backend_access_token')).called(1);
      verify(() => secure.delete(key: 'backend_refresh_token')).called(1);
    });
  }
}
