// SCR-10 AC-3 — sign-out through the real provider chain and the real route
// table: only the edges (Firebase repository, secure storage, backend) are
// fakes, so what is asserted is what the user ends up looking at.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/auth_exception.dart';
import 'package:posternung/core/network/session_expiry.dart';
import 'package:posternung/core/network/token_storage.dart';
import 'package:posternung/core/router/app_router.dart';
import 'package:posternung/core/router/app_routes.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/core/theme/app_colors.dart';
import 'package:posternung/features/auth/data/datasources/backend_auth_data_source.dart';
import 'package:posternung/features/auth/data/models/backend_user.dart';
import 'package:posternung/features/auth/domain/repositories/auth_repository.dart';
import 'package:posternung/features/auth/presentation/providers/auth_providers.dart';
import 'package:posternung/features/auth/presentation/providers/backend_session_provider.dart';
import 'package:posternung/features/auth/presentation/screens/login_screen.dart';
import 'package:posternung/features/auth/presentation/widgets/auth_error_banner.dart';
import 'package:posternung/features/privacy/presentation/screens/privacy_screen.dart';
import 'package:posternung/features/profile/presentation/screens/profile_screen.dart';

import '../../../../support/in_memory_token_storage.dart';
import '../../../../support/router_harness.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockBackend extends Mock implements BackendAuthDataSource {}

/// Secure storage that can be told to fail the way the platform channel does.
class _FlakyStorage extends InMemoryTokenStorage {
  _FlakyStorage() : super(accessToken: 'access', refreshToken: 'refresh');

  bool failRead = false;
  bool failClear = false;

  static PlatformException _error() =>
      PlatformException(code: 'keystore-broken', message: 'RAW-PLATFORM-TEXT');

  @override
  Future<String?> readRefreshToken() async {
    if (failRead) throw _error();
    return super.readRefreshToken();
  }

  @override
  Future<void> clear() async {
    if (failClear) throw _error();
    return super.clear();
  }
}

void main() {
  late _MockAuthRepository repository;
  late _MockBackend backend;
  late _FlakyStorage storage;

  setUp(() {
    repository = _MockAuthRepository();
    backend = _MockBackend();
    storage = _FlakyStorage();
    when(() => repository.signOut()).thenAnswer((_) async {});
    when(() => backend.logout(any())).thenAnswer((_) async {});
    when(() => backend.getMe(any())).thenAnswer(
      (_) async => BackendUser(
        id: 'u1',
        email: 'reader@example.com',
        isVerified: true,
        createdAt: DateTime.utc(2026),
      ),
    );
  });

  Future<ProviderContainer> pumpProfile(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repository),
          tokenStorageProvider.overrideWithValue(storage),
          backendAuthDataSourceProvider.overrideWithValue(backend),
        ],
        child: routedApp(routes: appRoutes, location: AppRoutes.profilePath),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    return ProviderScope.containerOf(
      tester.element(find.byType(ProfileScreen)),
    );
  }

  Finder signOutButton() => find.descendant(
    of: find.byType(ProfileScreen),
    matching: find.text(AppStrings.profileSignOutButton),
  );

  Future<void> confirmSignOut(WidgetTester tester) async {
    await tester.ensureVisible(signOutButton());
    await tester.tap(signOutButton());
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(AppStrings.profileSignOutConfirmConfirm),
      ),
    );
  }

  testWidgets('a clean sign-out revokes, clears and lands on login with no '
      'error', (tester) async {
    await pumpProfile(tester);

    await confirmSignOut(tester);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AuthErrorBanner), findsNothing);
    verify(() => backend.logout('refresh')).called(1);
    expect(storage.refreshToken, isNull);
  });

  testWidgets('(ก) Firebase sign-out fails but this device is cleared: that '
      'is a successful sign-out — no error on the login screen', (
    tester,
  ) async {
    when(
      () => repository.signOut(),
    ).thenThrow(const AuthException(code: 'network-request-failed'));
    final container = await pumpProfile(tester);

    await confirmSignOut(tester);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(storage.accessToken, isNull);
    expect(storage.refreshToken, isNull);
    expect(find.byType(AuthErrorBanner), findsNothing);
    expect(container.read(authViewModelProvider).hasError, isFalse);
  });

  testWidgets('(ข) the refresh token cannot be read: the local clear is still '
      'attempted and the user is signed out', (tester) async {
    await pumpProfile(tester);
    storage.failRead = true;

    await confirmSignOut(tester);
    await tester.pumpAndSettle();

    expect(storage.cleared, isTrue);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AuthErrorBanner), findsNothing);
    verifyNever(() => backend.logout(any()));
  });

  testWidgets('(ข) storage cannot be cleared: stays on profile with a safe '
      'message, can retry, and the error never reaches login', (tester) async {
    final container = await pumpProfile(tester);
    storage.failClear = true;

    await confirmSignOut(tester);
    await tester.pumpAndSettle();

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(storage.refreshToken, 'refresh');
    expect(find.text(AppStrings.profileSignOutFailed), findsOneWidget);
    expect(find.textContaining('RAW-PLATFORM-TEXT'), findsNothing);
    expect(find.textContaining('PlatformException'), findsNothing);
    expect(find.textContaining('keystore-broken'), findsNothing);
    expect(container.read(authViewModelProvider).hasError, isFalse);

    // The session dies some other way before the user retries: login must
    // not inherit the storage error.
    container.read(sessionExpiryProvider.notifier).markExpired();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AuthErrorBanner), findsNothing);
    expect(find.text(AppStrings.profileSignOutFailed), findsNothing);
  });

  testWidgets('(ข) retrying after a failed clear signs out', (tester) async {
    await pumpProfile(tester);
    storage.failClear = true;
    await confirmSignOut(tester);
    await tester.pumpAndSettle();

    storage.failClear = false;
    await confirmSignOut(tester);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AuthErrorBanner), findsNothing);
    expect(storage.refreshToken, isNull);
  });

  testWidgets('(ค) while signing out the button shows progress and cannot be '
      'pressed again', (tester) async {
    final pending = Completer<void>();
    when(() => repository.signOut()).thenAnswer((_) => pending.future);
    await pumpProfile(tester);

    await confirmSignOut(tester);
    await tester.pump(const Duration(seconds: 1));

    final Finder button = find.descendant(
      of: find.byType(ProfileScreen),
      matching: find.byWidgetPredicate((Widget w) => w is ButtonStyleButton),
    );
    expect(tester.widget<ButtonStyleButton>(button).onPressed, isNull);
    expect(
      find.descendant(
        of: button,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    await tester.tap(button, warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AlertDialog), findsNothing);

    // Leaving the tab mid-way and coming back must not re-arm the button.
    GoRouter.of(
      tester.element(find.byType(ProfileScreen)),
    ).go(AppRoutes.privacyPath);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ProfileScreen), findsNothing);
    GoRouter.of(
      tester.element(find.byType(PrivacyScreen)),
    ).go(AppRoutes.profilePath);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<ButtonStyleButton>(button).onPressed, isNull);

    pending.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    verify(() => repository.signOut()).called(1);
    verify(() => backend.logout('refresh')).called(1);
  });

  testWidgets('(ง) /auth/logout failing still signs this device out', (
    tester,
  ) async {
    when(
      () => backend.logout(any()),
    ).thenThrow(const AuthException(code: 'network_error'));
    await pumpProfile(tester);

    await confirmSignOut(tester);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AuthErrorBanner), findsNothing);
    expect(storage.refreshToken, isNull);
  });

  Future<void> failTheClear(WidgetTester tester) async {
    await pumpProfile(tester);
    storage.failClear = true;
    await confirmSignOut(tester);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.profileSignOutFailed), findsOneWidget);
  }

  testWidgets('the failure banner reads at 4.5:1 or better on the page '
      'ground, message and code alike', (tester) async {
    await failTheClear(tester);

    // The gradient goes from `surfaceDark` to black, so `surfaceDark` is the
    // lightest, and worst, ground under the text.
    double ratio(Color text) {
      final double a = Color.alphaBlend(
        text,
        AppColors.surfaceDark,
      ).computeLuminance();
      final double b = AppColors.surfaceDark.computeLuminance();
      return (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
    }

    final painted = tester
        .widgetList<RichText>(
          find.descendant(
            of: find.byType(AuthErrorBanner),
            matching: find.byType(RichText),
          ),
        )
        .toList();
    expect(painted, hasLength(2));
    for (final RichText text in painted) {
      expect(
        ratio(text.text.style!.color!),
        greaterThanOrEqualTo(4.5),
        reason: text.text.toPlainText(),
      );
    }
  });

  testWidgets('the failure banner is announced (live region)', (tester) async {
    final semantics = tester.ensureSemantics();
    await failTheClear(tester);

    expect(
      tester.getSemantics(find.text(AppStrings.profileSignOutFailed)),
      isSemantics(isLiveRegion: true),
    );
    semantics.dispose();
  });

  testWidgets('the busy button still has a name', (tester) async {
    final semantics = tester.ensureSemantics();
    final pending = Completer<void>();
    when(() => repository.signOut()).thenAnswer((_) => pending.future);
    await pumpProfile(tester);
    await confirmSignOut(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(
      tester.getSemantics(
        find.descendant(
          of: find.byType(ProfileScreen),
          matching: find.byType(FilledButton),
        ),
      ),
      isSemantics(
        label: AppStrings.profileSigningOut,
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );

    pending.complete();
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets('the failure banner is gone while the retry runs', (
    tester,
  ) async {
    await failTheClear(tester);

    final pending = Completer<void>();
    when(() => repository.signOut()).thenAnswer((_) => pending.future);
    await confirmSignOut(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(AuthErrorBanner), findsNothing);
    expect(find.text(AppStrings.profileSignOutFailed), findsNothing);

    pending.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AuthErrorBanner), findsOneWidget);
  });

  testWidgets('the session ending while the confirm dialog is open: '
      'confirming does nothing and throws nothing', (tester) async {
    final container = await pumpProfile(tester);
    await tester.tap(signOutButton());
    await tester.pumpAndSettle();

    container.read(sessionExpiryProvider.notifier).markExpired();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(AppStrings.profileSignOutConfirmConfirm),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    verifyNever(() => repository.signOut());
  });
}
