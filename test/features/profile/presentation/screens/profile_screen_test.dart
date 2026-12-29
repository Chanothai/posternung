import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/router/app_router.dart';
import 'package:posternung/core/router/app_routes.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/features/auth/domain/entities/auth_user.dart';
import 'package:posternung/features/auth/presentation/providers/auth_providers.dart';
import 'package:posternung/features/auth/presentation/providers/session_provider.dart';
import 'package:posternung/features/orders/domain/repositories/orders_repository.dart';
import 'package:posternung/features/orders/presentation/providers/orders_providers.dart';
import 'package:posternung/features/orders/presentation/screens/orders_screen.dart';
import 'package:posternung/features/poster/domain/entities/paginated_posters.dart';
import 'package:posternung/features/poster/domain/repositories/poster_repository.dart';
import 'package:posternung/features/poster/presentation/providers/poster_providers.dart';
import 'package:posternung/features/privacy/presentation/screens/privacy_screen.dart';
import 'package:posternung/features/profile/presentation/screens/profile_screen.dart';
import 'package:posternung/features/terms/presentation/screens/terms_screen.dart';

import '../../../../support/router_harness.dart';

class _MockPosterRepository extends Mock implements PosterRepository {}

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class FakeSignOutViewModel extends SignOutViewModel {
  bool signOutCalled = false;

  @override
  FutureOr<void> build() {}

  @override
  Future<void> signOut() async {
    signOutCalled = true;
  }
}

void main() {
  late FakeSignOutViewModel signOutViewModel;

  setUp(() {
    signOutViewModel = FakeSignOutViewModel();
  });

  const emailUser = AuthUser(uid: 'u1', email: 'reader@example.com');
  const phoneUser = AuthUser(uid: 'u2');

  Widget wrapSession(AsyncValue<AuthUser?> session) => ProviderScope(
    overrides: [
      signOutViewModelProvider.overrideWith(() => signOutViewModel),
      sessionProvider.overrideWithValue(session),
    ],
    child: routedApp(routes: routesHosting(const ProfileScreen())),
  );

  Widget wrap(AuthUser user) => wrapSession(AsyncData<AuthUser?>(user));

  /// The real route table, started on `/profile` behind its real `AuthGate`.
  Future<GoRouter> pumpOnRealTable(WidgetTester tester) async {
    final orders = _MockOrdersRepository();
    when(
      () => orders.listMyOrders(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
      ),
    ).thenAnswer((_) => Completer<Never>().future);
    late GoRouter router;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWithValue(
            const AsyncData<AuthUser?>(emailUser),
          ),
          ordersRepositoryProvider.overrideWithValue(orders),
        ],
        child: routedApp(
          routes: appRoutes,
          location: AppRoutes.profilePath,
          onRouter: (r) => router = r,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  group('identity (AC-1)', () {
    testWidgets('shows the signed-in email when there is one', (tester) async {
      await tester.pumpWidget(wrap(emailUser));
      await tester.pumpAndSettle();

      expect(find.text('reader@example.com'), findsOneWidget);
      expect(find.text(AppStrings.profilePhoneLoginLabel), findsNothing);
    });

    testWidgets(
      'a phone-authenticated user (no email) sees "เข้าสู่ระบบด้วยเบอร์โทร" '
      'and nothing that looks like a phone number — AuthUser carries no phone '
      'to leak in the first place (A4-D2 #5)',
      (tester) async {
        await tester.pumpWidget(wrap(phoneUser));
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.profilePhoneLoginLabel), findsOneWidget);
        // Closed-world over every Text on screen: none of them may look like
        // a Thai mobile number (leading 0, 9-10 digits).
        final phoneShaped = RegExp(r'0\d{8,9}');
        final allText = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? '')
            .join(' | ');
        expect(
          phoneShaped.hasMatch(allText),
          isFalse,
          reason: 'found a phone-number-shaped string in: $allText',
        );
      },
    );

    testWidgets('a session still loading claims nothing about the user', (
      tester,
    ) async {
      await tester.pumpWidget(wrapSession(const AsyncLoading<AuthUser?>()));
      await tester.pump();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text(AppStrings.profilePhoneLoginLabel), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('a momentarily empty session claims nothing either', (
      tester,
    ) async {
      await tester.pumpWidget(wrapSession(const AsyncData<AuthUser?>(null)));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text(AppStrings.profilePhoneLoginLabel), findsNothing);
    });
  });

  group('menu (AC-2)', () {
    testWidgets('closed-world: everything tappable on the page', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(wrap(emailUser));
      await tester.pumpAndSettle();

      final tappable = <String>[];
      void visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        if (data.hasAction(SemanticsAction.tap) ||
            data.hasAction(SemanticsAction.longPress)) {
          tappable.add(data.label);
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(
        tester
            .binding
            .renderViews
            .first
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );

      expect(
        tappable,
        unorderedEquals(<String>[
          AppStrings.ordersTitle,
          AppStrings.termsPageTitle,
          AppStrings.privacyPageTitle,
          AppStrings.profileSignOutButton,
          AppStrings.homeNavHome,
          AppStrings.homeNavOrders,
          AppStrings.homeNavProfile,
        ]),
      );
      semantics.dispose();
    });

    testWidgets('the support row shows the LINE id, has no chevron and no tap '
        'target', (tester) async {
      await tester.pumpWidget(wrap(emailUser));
      await tester.pumpAndSettle();

      final line = find.text('LINE @frameshine');
      expect(line, findsOneWidget);
      expect(find.text(AppStrings.profileSupportTitle), findsOneWidget);
      expect(
        find.ancestor(of: line, matching: find.byType(InkResponse)),
        findsNothing,
      );
      expect(
        find.ancestor(of: line, matching: find.byType(GestureDetector)),
        findsNothing,
      );
      // One chevron per row that goes somewhere, and no more.
      expect(find.byIcon(Icons.chevron_right), findsNWidgets(3));
      // Nothing from the design that has no feature behind it.
      expect(find.byType(IconButton), findsNothing);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byType(CircleAvatar), findsNothing);
      expect(find.byIcon(Icons.settings), findsNothing);
    });

    testWidgets('my orders switches to the orders tab (go, not push)', (
      tester,
    ) async {
      final router = await pumpOnRealTable(tester);

      await tester.tap(find.text(AppStrings.ordersTitle));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(router.state.uri.toString(), AppRoutes.ordersPath);
      expect(find.byType(OrdersScreen), findsOneWidget);
      expect(router.canPop(), isFalse);
    });

    for (final (String label, String path, Type screen) in [
      (AppStrings.termsPageTitle, AppRoutes.termsPath, TermsScreen),
      (AppStrings.privacyPageTitle, AppRoutes.privacyPath, PrivacyScreen),
    ]) {
      testWidgets('$path opens from its row; system back returns to profile', (
        tester,
      ) async {
        final router = await pumpOnRealTable(tester);

        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(router.state.uri.toString(), path);
        expect(find.byType(screen), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(router.state.uri.toString(), AppRoutes.profilePath);
        expect(find.byType(ProfileScreen), findsOneWidget);
      });

      testWidgets('$path: the page\'s own back button returns to profile', (
        tester,
      ) async {
        final router = await pumpOnRealTable(tester);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();

        expect(router.state.uri.toString(), AppRoutes.profilePath);
      });
    }
  });

  group('sign-out dialog (AC-3 · AC-4)', () {
    Future<void> openDialog(WidgetTester tester) async {
      await tester.pumpWidget(wrap(emailUser));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.profileSignOutButton));
      await tester.pumpAndSettle();
    }

    testWidgets('tapping sign out opens a confirm dialog — signOut is not '
        'called yet', (tester) async {
      await openDialog(tester);

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(signOutViewModel.signOutCalled, isFalse);
    });

    testWidgets('cancelling the confirm dialog does NOT sign out', (
      tester,
    ) async {
      await openDialog(tester);

      await tester.tap(find.text(AppStrings.profileSignOutConfirmCancel));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(signOutViewModel.signOutCalled, isFalse);
    });

    testWidgets('confirming the dialog signs out', (tester) async {
      await openDialog(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(AppStrings.profileSignOutConfirmConfirm),
        ),
      );
      await tester.pumpAndSettle();

      expect(signOutViewModel.signOutCalled, isTrue);
    });

    testWidgets('neither the page nor the dialog promises that every device '
        'or the current access token is cut off at once', (tester) async {
      await openDialog(tester);

      // Guards the premise: the dialog's copy is what is being scanned.
      expect(find.text(AppStrings.profileSignOutConfirmBody), findsOneWidget);
      final allText = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .join(' | ')
          .toLowerCase();
      for (final String promise in const [
        'ทุกอุปกรณ์',
        'ทุกเครื่อง',
        'อุปกรณ์อื่น',
        'ทันที',
        'เดี๋ยวนี้',
        'all devices',
        'everywhere',
        'immediately',
      ]) {
        expect(allText, isNot(contains(promise)));
      }
    });
  });

  group('small screen and large text', () {
    for (final double scale in [1.0, 2.0, 3.0]) {
      testWidgets('320 dp at text scale $scale: no overflow, sign out is '
          'reachable', (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(
          wrap(
            const AuthUser(
              uid: 'u1',
              email: 'a.very.long.mailbox.name@subdomain.example.com',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final button = find.byType(FilledButton);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets(
    'F7 — system back does not leave the app: it lands on /home instead '
    '(ADR-0037 A4-D2 #6, PopScope(canPop: false))',
    (tester) async {
      final repository = _MockPosterRepository();
      when(
        () => repository.listPosters(
          limit: any(named: 'limit'),
          offset: any(named: 'offset'),
        ),
      ).thenAnswer(
        (_) async =>
            const PaginatedPosters(items: [], total: 0, limit: 20, offset: 0),
      );
      late GoRouter router;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            signOutViewModelProvider.overrideWith(() => signOutViewModel),
            sessionProvider.overrideWithValue(
              const AsyncData<AuthUser?>(emailUser),
            ),
            posterRepositoryProvider.overrideWithValue(repository),
          ],
          child: routedApp(
            routes: routesHosting(const ProfileScreen()),
            onRouter: (r) => router = r,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(router.state.uri.toString(), AppRoutes.homePath);
    },
  );
}
