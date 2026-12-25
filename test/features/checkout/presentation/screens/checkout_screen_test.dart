import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/core/router/app_router.dart';
import 'package:posternung/features/terms/presentation/providers/terms_providers.dart';
import 'package:posternung/core/router/app_routes.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/core/theme/app_colors.dart';
import 'package:posternung/core/theme/app_theme.dart';
import 'package:posternung/features/checkout/presentation/checkout_flow_observer.dart';
import 'package:posternung/features/checkout/domain/entities/order.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/features/checkout/domain/entities/reservation.dart';
import 'package:posternung/features/checkout/domain/entities/shipping_address.dart';
import 'package:posternung/features/checkout/domain/repositories/checkout_repository.dart';
import 'package:posternung/features/checkout/presentation/providers/checkout_flow_provider.dart';
import 'package:posternung/features/checkout/presentation/providers/checkout_providers.dart';
import 'package:posternung/features/checkout/presentation/screens/checkout_screen.dart';
import 'package:posternung/features/checkout/presentation/widgets/checkout_address_form.dart';
import 'package:posternung/features/checkout/presentation/widgets/checkout_reservation_lost_view.dart';
import 'package:posternung/features/checkout/presentation/widgets/checkout_terms_acceptance.dart';
import 'package:posternung/features/terms/presentation/screens/terms_screen.dart';
import 'package:posternung/features/terms/presentation/terms_content.dart';
import 'package:posternung/features/poster/domain/entities/poster_detail.dart';
import 'package:posternung/features/poster/domain/entities/poster_status.dart';

import '../../../../support/backend_envelope_fixture.dart';
import '../../../../support/checkout_flow_harness.dart';
import '../../../../support/manual_stopwatch.dart';

class MockCheckoutRepository extends Mock implements CheckoutRepository {}

PosterDetail _poster() => PosterDetail(
  id: 'p1',
  title: 'Blade Runner',
  price: '450.00',
  status: PosterStatus.available,
  conditionGrade: null,
  eraDecade: 1980,
  studio: 'Warner Bros',
  primaryImageUrl: null,
  tmdbId: null,
  size: null,
  description: null,
  isAuthenticated: true,
  authenticityNote: null,
  provenance: null,
  images: const [],
  createdAt: DateTime(2024),
  posterType: null,
  releaseRegion: null,
  releaseDateText: null,
  releaseDate: null,
  copyrightYear: null,
  sizeFormat: null,
  year: null,
  restorationStatus: null,
  restorationNote: null,
);

Order _createdOrder() => Order(
  id: 'o1',
  orderNo: 'PN-260916-0001',
  posterId: 'p1',
  status: OrderStatus.awaitingPayment,
  itemPrice: '450.00',
  shippingFee: '0.00',
  totalAmount: '450.00',
  itemTitle: 'Blade Runner',
  createdAt: DateTime.utc(2026, 9, 16),
);

CheckoutFlowState _flow({Duration span = const Duration(minutes: 30)}) {
  final createdAt = DateTime.utc(2026, 9, 16, 15, 30);
  return CheckoutFlowState(
    reservation: Reservation(
      id: 'r1',
      posterId: 'p1',
      createdAt: createdAt,
      expiresAt: createdAt.add(span),
    ),
    posterSnapshot: _poster(),
    stopwatch: ManualStopwatch(),
  );
}

/// Self-contained harness for `CheckoutScreen` alone — not the real route
/// table (that wiring is covered separately in `app_router_test.dart`, B1's
/// own scope). `/home` and `/privacy` are stand-in destinations so a tap on
/// "กลับหน้าแรก"/the privacy link can be asserted by the resulting location
/// without pulling in `AuthGate`/`HomeScreen`'s own dependencies.
Widget _harness({
  required CheckoutRepository repository,
  CheckoutFlowState? flow,
  void Function(GoRouter router)? onRouter,
  TermsDocument? termsDocument,
  bool realTermsRoute = false,
}) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => CheckoutScreen(posterSnapshot: _poster()),
      ),
      GoRoute(
        path: AppRoutes.homePath,
        builder: (_, _) => const Text('HOME_STUB'),
      ),
      GoRoute(
        path: AppRoutes.privacyPath,
        builder: (_, _) => const Text('PRIVACY_STUB'),
      ),
      // `realTermsRoute` takes the route object out of the app's own table
      // (`appRoutes`), so a wiring test visits what the app really builds.
      if (realTermsRoute)
        appRoutes.whereType<GoRoute>().firstWhere(
          (r) => r.path == AppRoutes.termsPath,
        )
      else
        GoRoute(
          path: AppRoutes.termsPath,
          builder: (_, _) => const _TermsStub(),
        ),
      GoRoute(
        path: AppRoutes.ordersPath,
        builder: (_, _) => const Text('ORDERS_STUB'),
      ),
      // Stand-in for the payment page: it shows the id it was given and
      // whether anything rode along in `extra` (nothing may — AC-18).
      GoRoute(
        path: AppRoutes.orderPaymentPath,
        name: AppRoutes.orderPaymentName,
        builder: (_, state) => Text(
          'PAYMENT_STUB '
          '${state.pathParameters[AppRoutes.orderIdParam]} '
          'extra=${state.extra}',
        ),
      ),
    ],
  );
  onRouter?.call(router);
  return ProviderScope(
    overrides: [
      checkoutRepositoryProvider.overrideWithValue(repository),
      checkoutFlowProvider.overrideWith(
        () => SeededCheckoutFlow(flow ?? _flow()),
      ),
      if (termsDocument != null)
        termsDocumentProvider.overrideWithValue(termsDocument),
    ],
    // `AppTheme.dark()` — the theme `main.dart` installs. Not optional here:
    // since SCR-07 B9 the form's fill/borders/padding and the CTA's shape
    // come from the theme, so a harness without it would render the
    // `ThemeData` default and the 422 highlight below (which points at the
    // theme's own `errorBorder`) would silently never paint.
    child: MaterialApp.router(theme: AppTheme.dark(), routerConfig: router),
  );
}

/// Stand-in for `/terms` with a way back, so a test can leave the checkout
/// form on screen, visit the terms route and return to the same State.
class _TermsStub extends StatelessWidget {
  const _TermsStub();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        const Text('TERMS_STUB'),
        TextButton(
          onPressed: () => context.pop(),
          child: const Text('BACK_FROM_TERMS'),
        ),
      ],
    ),
  );
}

/// The screen **pushed** on top of an origin route, wired with the real
/// [CheckoutFlowObserver] — for the B9-1 back tests, whose subject is
/// leaving `/checkout` the way a user does (header button, system back) and
/// what that does to `checkoutFlowProvider`.
///
/// The router is built inside a `Provider` because the observer needs a
/// `Ref` — the same shape `routerProvider` uses in `app_router.dart`. The
/// route is registered under [AppRoutes.checkoutName], which is what the
/// observer's `didPush`/`didPop`/`didRemove` key on; a nameless route would leave the flow
/// untouched and the assertion on `null` would be testing nothing.
final Provider<GoRouter> _pushedRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Text('ORIGIN_STUB')),
      GoRoute(
        path: AppRoutes.checkoutPath,
        name: AppRoutes.checkoutName,
        builder: (_, _) => CheckoutScreen(posterSnapshot: _poster()),
      ),
    ],
    observers: [CheckoutFlowObserver(ref)],
  );
  ref.onDispose(router.dispose);
  return router;
});

Widget _pushedHarness({
  required CheckoutRepository repository,
  required void Function(GoRouter router) onRouter,
}) {
  return ProviderScope(
    overrides: [
      checkoutRepositoryProvider.overrideWithValue(repository),
      checkoutFlowProvider.overrideWith(() => SeededCheckoutFlow(_flow())),
    ],
    child: Consumer(
      builder: (context, ref, _) {
        final router = ref.watch(_pushedRouterProvider);
        onRouter(router);
        return MaterialApp.router(theme: AppTheme.dark(), routerConfig: router);
      },
    ),
  );
}

void main() {
  late MockCheckoutRepository repository;

  setUpAll(() {
    registerFallbackValue(
      const ShippingAddress(
        recipientName: 'x',
        recipientPhone: 'x',
        addressLine: 'x',
        province: 'x',
        postalCode: 'x',
      ),
    );
  });

  setUp(() {
    repository = MockCheckoutRepository();
  });

  final termsCheckbox = find.byType(Checkbox);

  Future<void> acceptTerms(WidgetTester tester) async {
    await Scrollable.ensureVisible(
      tester.element(termsCheckbox),
      alignment: 0.5,
    );
    await tester.pump();
    await tester.tap(termsCheckbox);
    await tester.pump();
  }

  /// Fills the seven fields and — unless [accept] is false — ticks the terms
  /// box, which `POST /orders` now needs (ADR-0038 D1).
  Future<void> fillValidForm(WidgetTester tester, {bool accept = true}) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'สมชาย ใจดี'); // recipient name
    await tester.enterText(fields.at(1), '0812345678'); // recipient phone
    await tester.enterText(fields.at(2), '123 ถนนสุขุมวิท'); // address line
    // sub_district (3), district (4) — left blank, optional
    await tester.enterText(fields.at(5), 'กรุงเทพมหานคร'); // province
    await tester.enterText(fields.at(6), '10110'); // postal code
    if (accept) await acceptTerms(tester);
  }

  // Since SCR-07 B9 the submit button sits in the sticky bottom bar
  // (`Scaffold.bottomNavigationBar`), not inside the scroll view — it is
  // always on screen, so no `ensureVisible` is needed (or possible: there is
  // no `Scrollable` above it).
  Future<void> tapSubmit(WidgetTester tester) async {
    await tester.tap(find.text('ยืนยันคำสั่งซื้อ'));
  }

  /// Scrolls [finder] to the **middle** of the viewport. Since B9 the body
  /// extends under the blurred sticky bar (`Scaffold.extendBody`), so
  /// `tester.ensureVisible` — which scrolls the minimum, leaving the target
  /// hugging the viewport's bottom edge — parks it exactly under the bar,
  /// where a tap lands on the bar instead. Centering is what a finger
  /// scrolling past the bar ends up doing anyway.
  Future<void> scrollToCenter(WidgetTester tester, Finder finder) async {
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pump();
  }

  testWidgets('renders the summary, the AC-3 shipping note verbatim, and '
      'the countdown', (tester) async {
    await tester.pumpWidget(_harness(repository: repository));
    await tester.pump();

    expect(find.text('Blade Runner'), findsOneWidget);
    // F3 — BUSINESS_RULES.md BR-B3: the product price must be on this
    // screen. `formatThbPrice('450.00')` — matches the fixture's price
    // exactly, not just "some text is there".
    expect(find.text('฿450.00'), findsOneWidget);
    expect(
      find.text(
        'ค่าส่งรวมในราคาแล้ว โปสเตอร์ส่งในท่อแข็งหรือแฟ้มแข็งแบบแบน '
        'ตามสภาพและขนาดของใบนั้น',
      ),
      findsOneWidget,
    );
    expect(find.text('30:00'), findsOneWidget);
  });

  testWidgets(
    'F11 — tapping the privacy link navigates to /privacy, and the only '
    'checkbox on the page is the terms one, outside the address form and '
    'apart from the privacy link (ADR-0020 D2: the privacy notice has no '
    'consent control — the link itself is its only affordance)',
    (tester) async {
      late GoRouter router;
      await tester.pumpWidget(
        _harness(repository: repository, onRouter: (r) => router = r),
      );
      await tester.pump();

      // Closed world: exactly one checkbox on the whole screen, it belongs
      // to the terms card, and neither the address form nor the privacy
      // link has one.
      expect(find.byType(Checkbox), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CheckoutTermsAcceptance),
          matching: find.byType(Checkbox),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(CheckoutAddressForm),
          matching: find.byType(Checkbox),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(CheckoutTermsAcceptance),
          matching: find.text('อ่านประกาศเกี่ยวกับความเป็นส่วนตัว'),
        ),
        findsNothing,
      );

      // The link sits below the fold on the default 800x600 surface — it
      // has to be scrolled into the clear (see `scrollToCenter`), or the tap
      // lands on whatever actually occupies that offset instead.
      final privacyLink = find.text('อ่านประกาศเกี่ยวกับความเป็นส่วนตัว');
      await scrollToCenter(tester, privacyLink);

      // `pump()`, not `pumpAndSettle()` — the privacy link *pushes*
      // `/privacy` on top of `/`, so `CheckoutScreen` (and its live
      // `reservationCountdownProvider` `Timer.periodic`, per this file's
      // own `_harness` doc trail) stays mounted underneath and never settles
      // (same trap `app_router_test.dart`'s `pumpAt` doc comment names).
      await tester.tap(privacyLink);
      await tester.pump();
      await tester.pump();

      expect(router.state.uri.toString(), AppRoutes.privacyPath);
      expect(find.text('PRIVACY_STUB'), findsOneWidget);
    },
  );

  testWidgets(
    'tapping submit with required fields empty does NOT call createOrder '
    '(client-side validation runs first)',
    (tester) async {
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();

      await tapSubmit(tester);
      await tester.pump();

      verifyNever(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      );
      expect(find.text('กรุณากรอกข้อมูลนี้ให้ครบ'), findsWidgets);
    },
  );

  group('CheckoutOrderCreated', () {
    Future<void> reachOrderCreated(
      WidgetTester tester, {
      void Function(GoRouter router)? onRouter,
      String id = 'o1',
    }) async {
      when(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      ).thenAnswer(
        (_) async => Order(
          id: id,
          orderNo: 'PN-260916-0001',
          posterId: 'p1',
          status: OrderStatus.awaitingPayment,
          itemPrice: '450.00',
          shippingFee: '0.00',
          totalAmount: '450.00',
          itemTitle: 'Blade Runner',
          createdAt: DateTime.utc(2026, 9, 16),
        ),
      );

      await tester.pumpWidget(
        _harness(repository: repository, onRouter: onRouter),
      );
      await tester.pump();
      await fillValidForm(tester);
      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();
    }

    testWidgets(
      'a successful submit shows order_no + "รอชำระเงิน", the approved '
      'sentence, and exactly THREE tappable controls — "ไปชำระเงิน" (the '
      'primary one), "กลับหน้าแรก", and the header back button (B9-1) — '
      'closed-world (test-quality §4)',
      (tester) async {
        await reachOrderCreated(tester);

        expect(find.text('บันทึกคำสั่งซื้อแล้ว'), findsOneWidget);
        expect(find.textContaining('PN-260916-0001'), findsOneWidget);
        expect(find.text('รอชำระเงิน'), findsOneWidget);
        // The owner's sentence, character for character.
        expect(
          find.text(
            'โปสเตอร์ใบนี้ถูกกันไว้ให้คุณแล้ว กรุณาชำระเงินภายในเวลาที่กำหนด',
          ),
          findsOneWidget,
        );

        // Closed-world: no "สำเร็จ", no promise to get in touch, and the old
        // "payment opens in the next release" is gone for good.
        expect(find.textContaining('สำเร็จ'), findsNothing);
        expect(find.textContaining('ทางร้านจะติดต่อ'), findsNothing);
        expect(find.textContaining('รุ่นถัดไป'), findsNothing);
        expect(find.textContaining('จะเปิด'), findsNothing);

        // Exactly three tappable controls on the whole screen, each one
        // accounted for by name. Anything else — a share, a second CTA —
        // fails here.
        final tappable = <Finder>[
          find.byWidgetPredicate(
            (w) => w is ElevatedButton && w.onPressed != null,
          ),
          find.byWidgetPredicate(
            (w) => w is OutlinedButton && w.onPressed != null,
          ),
          find.byWidgetPredicate((w) => w is TextButton && w.onPressed != null),
          find.byWidgetPredicate(
            (w) => w is FilledButton && w.onPressed != null,
          ),
          find.byWidgetPredicate((w) => w is IconButton && w.onPressed != null),
        ];
        final total = tappable.fold<int>(
          0,
          (sum, f) => sum + tester.widgetList(f).length,
        );
        expect(total, 3);
        expect(
          find.ancestor(
            of: find.text('ไปชำระเงิน'),
            matching: find.byType(ElevatedButton),
          ),
          findsOneWidget,
          reason: '"ไปชำระเงิน" is the primary (accent) button',
        );
        expect(
          find.ancestor(
            of: find.text('กลับหน้าแรก'),
            matching: find.byType(OutlinedButton),
          ),
          findsOneWidget,
        );
        expect(
          find.byTooltip(AppStrings.checkoutBackButtonTooltip),
          findsOneWidget,
        );

        await tester.tap(find.text('กลับหน้าแรก'));
        await tester.pumpAndSettle();
        expect(find.text('HOME_STUB'), findsOneWidget);
      },
    );

    testWidgets('🔴 "ไปชำระเงิน" opens /orders/<the API\'s order id>/payment '
        'and carries NOTHING in `extra` (AC-18 mutation: pass the account '
        'or the order through `extra`)', (tester) async {
      late GoRouter router;
      await reachOrderCreated(
        tester,
        id: 'order-from-api-7',
        onRouter: (r) => router = r,
      );

      await tester.tap(find.text('ไปชำระเงิน'));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/orders/order-from-api-7/payment');
      expect(router.state.extra, isNull);
      expect(
        find.text('PAYMENT_STUB order-from-api-7 extra=null'),
        findsOneWidget,
      );
    });

    testWidgets('the id is encoded into the path, so an id with a slash '
        'cannot add a segment', (tester) async {
      late GoRouter router;
      await reachOrderCreated(tester, id: 'a/b', onRouter: (r) => router = r);

      await tester.tap(find.text('ไปชำระเงิน'));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/orders/a%2Fb/payment');
      expect(find.text('PAYMENT_STUB a/b extra=null'), findsOneWidget);
    });

    testWidgets('🔴 back from the payment page lands on the ORDERS tab — not '
        'on the order-created view that still says "รอชำระเงิน" (M-3)', (
      tester,
    ) async {
      late GoRouter router;
      await reachOrderCreated(tester, onRouter: (r) => router = r);

      await tester.tap(find.text('ไปชำระเงิน'));
      await tester.pumpAndSettle();
      expect(find.textContaining('PAYMENT_STUB'), findsOneWidget);
      expect(find.text('บันทึกคำสั่งซื้อแล้ว'), findsNothing);

      router.pop();
      await tester.pumpAndSettle();

      expect(find.text('ORDERS_STUB'), findsOneWidget);
      expect(router.state.uri.toString(), AppRoutes.ordersPath);
      expect(find.text('บันทึกคำสั่งซื้อแล้ว'), findsNothing);
      expect(router.canPop(), isFalse, reason: 'checkout is not underneath');
    });

    group('320 px wide at 2.0x text', () {
      testWidgets('both buttons and the sentences fit, nothing overflows', (
        tester,
      ) async {
        // The order is placed at the default size and only THEN is the
        // screen shrunk, so what is measured is the order-created view alone
        // (the form has its own 320 x 2.0 test in the terms group below).
        await reachOrderCreated(tester);
        expect(find.text('บันทึกคำสั่งซื้อแล้ว'), findsOneWidget);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
        for (final label in ['ไปชำระเงิน', 'กลับหน้าแรก']) {
          final f = find.text(label);
          await tester.ensureVisible(f);
          await tester.pump();
          expect(f, findsOneWidget);
          final rect = tester.getRect(f);
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(320));
        }
      });
    });
  });

  group('terms acceptance (SCR-08 AC-19 · ADR-0038)', () {
    void stubCreateOrder() {
      when(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      ).thenAnswer(
        (_) async => Order(
          id: 'o1',
          orderNo: 'PN-260916-0001',
          posterId: 'p1',
          status: OrderStatus.awaitingPayment,
          itemPrice: '450.00',
          shippingFee: '0.00',
          totalAmount: '450.00',
          itemTitle: 'Blade Runner',
          createdAt: DateTime.utc(2026, 9, 16),
        ),
      );
    }

    void verifyNeverCreated() => verifyNever(
      () => repository.createOrder(
        reservationId: any(named: 'reservationId'),
        shippingAddress: any(named: 'shippingAddress'),
        termsVersion: any(named: 'termsVersion'),
      ),
    );

    bool ticked(WidgetTester tester) =>
        tester.widget<Checkbox>(termsCheckbox).value ?? false;

    testWidgets('starts UNticked, with the owner-approved label and the '
        'Closed Beta badge in the same card as the box', (tester) async {
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();

      expect(ticked(tester), isFalse);
      expect(find.text('ฉันอ่านและยอมรับเงื่อนไขการซื้อขาย'), findsOneWidget);
      // The badge is *at the point of accepting*: a descendant of the very
      // card that holds the checkbox, not just somewhere on the page.
      final card = find.byType(CheckoutTermsAcceptance);
      expect(
        find.descendant(of: card, matching: find.text('ฉบับทดลอง Closed Beta')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.byType(Checkbox)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.text(AppStrings.checkoutTermsLinkText),
        ),
        findsOneWidget,
      );
    });

    testWidgets('submitting without the tick sends nothing, tells the buyer '
        'what to do, and leaves the button live', (tester) async {
      stubCreateOrder();
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester, accept: false);

      // No message before an attempt — the box is not nagging on arrival.
      expect(find.text(AppStrings.checkoutTermsRequiredError), findsNothing);

      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();

      verifyNeverCreated();
      expect(find.text(AppStrings.checkoutTermsRequiredError), findsOneWidget);
      // Not a silently greyed-out button.
      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'ยืนยันคำสั่งซื้อ'),
      );
      expect(button.onPressed, isNotNull);
    });

    testWidgets('ticking after the message clears it, and the next submit '
        'sends exactly the version in terms_content.dart', (tester) async {
      stubCreateOrder();
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester, accept: false);
      await tapSubmit(tester);
      await tester.pump();
      expect(find.text(AppStrings.checkoutTermsRequiredError), findsOneWidget);

      await acceptTerms(tester);
      expect(ticked(tester), isTrue);
      expect(find.text(AppStrings.checkoutTermsRequiredError), findsNothing);

      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();

      verify(
        () => repository.createOrder(
          reservationId: 'r1',
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: kTermsVersion,
        ),
      ).called(1);
    });

    testWidgets('unticking again blocks the submit again', (tester) async {
      stubCreateOrder();
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester);
      await acceptTerms(tester); // second tap = untick
      expect(ticked(tester), isFalse);

      await tapSubmit(tester);
      await tester.pump();

      verifyNeverCreated();
      expect(find.text(AppStrings.checkoutTermsRequiredError), findsOneWidget);
    });

    testWidgets('the form (all seven fields and the tick) survives a trip to '
        '/terms and back', (tester) async {
      late GoRouter router;
      await tester.pumpWidget(
        _harness(repository: repository, onRouter: (r) => router = r),
      );
      await tester.pump();
      await fillValidForm(tester);

      final link = find.text(AppStrings.checkoutTermsLinkText);
      await scrollToCenter(tester, link);
      await tester.tap(link);
      await tester.pump();
      await tester.pump();
      expect(router.state.uri.toString(), AppRoutes.termsPath);
      expect(find.text('TERMS_STUB'), findsOneWidget);

      await tester.tap(find.text('BACK_FROM_TERMS'));
      await tester.pump();
      await tester.pump();
      expect(router.state.uri.toString(), '/');

      final texts = tester
          .widgetList<TextFormField>(find.byType(TextFormField))
          .map((f) => f.controller!.text)
          .toList();
      expect(texts, [
        'สมชาย ใจดี',
        '0812345678',
        '123 ถนนสุขุมวิท',
        '',
        '',
        'กรุงเทพมหานคร',
        '10110',
      ]);
      expect(ticked(tester), isTrue);
    });

    testWidgets('409 TERMS_VERSION_MISMATCH shows the backend sentence '
        'verbatim, keeps the form and the reservation, and is NOT told as an '
        'expired reservation', (tester) async {
      const backendSentence = 'ประโยคจาก backend ฉบับเงื่อนไขไม่ตรง';
      when(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      ).thenThrow(
        OrderException.fromEnvelope(
          backendEnvelopeFixture(
            code: 'TERMS_VERSION_MISMATCH',
            message: backendSentence,
            statusCode: 409,
          ),
        ),
      );
      late ProviderContainer container;
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      container = ProviderScope.containerOf(
        tester.element(find.byType(CheckoutScreen)),
      );
      await fillValidForm(tester);
      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();

      expect(find.text(backendSentence), findsOneWidget);
      // Not the "reservation lost" branch of the other 409s.
      expect(find.byType(CheckoutReservationLostView), findsNothing);
      expect(find.text(AppStrings.checkoutReservationLostTitle), findsNothing);
      expect(
        find.text(AppStrings.checkoutErrorReservationExpired),
        findsNothing,
      );
      expect(find.text(AppStrings.checkoutErrorReservationUsed), findsNothing);
      // The form is still there with what was typed, ready to retry.
      expect(find.byType(TextFormField), findsNWidgets(7));
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        'สมชาย ใจดี',
      );
      expect(find.text('ยืนยันคำสั่งซื้อ'), findsOneWidget);
      // The reservation is still the flow's.
      expect(container.read(checkoutFlowProvider), isNotNull);
    });

    testWidgets('409 TERMS_VERSION_MISMATCH without a message falls back to '
        'the approved sentence, not the generic server error', (tester) async {
      when(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      ).thenThrow(const OrderException(code: 'TERMS_VERSION_MISMATCH'));
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester);
      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();

      expect(
        find.text('เงื่อนไขการซื้อขายมีการปรับปรุง กรุณาอัปเดตแอปก่อนสั่งซื้อ'),
        findsOneWidget,
      );
      expect(find.text(AppStrings.authErrorServer), findsNothing);
    });

    testWidgets('320 wide at 2.0x text under the real theme: the whole page '
        'including the terms card and its message lays out without '
        'overflow', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester, accept: false);
      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();
      await scrollToCenter(tester, find.byType(CheckoutTermsAcceptance));

      expect(tester.takeException(), isNull);
      expect(find.text(AppStrings.checkoutTermsRequiredError), findsOneWidget);
      expect(find.text('ฉบับทดลอง Closed Beta'), findsOneWidget);
      final rect = tester.getRect(find.byType(CheckoutTermsAcceptance));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
    });
  });

  group('terms acceptance — wiring, accessibility, expiry (critic round 1)', () {
    void stubCreateOrder() {
      when(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      ).thenAnswer((_) async => _createdOrder());
    }

    void verifyNeverCreated() => verifyNever(
      () => repository.createOrder(
        reservationId: any(named: 'reservationId'),
        shippingAddress: any(named: 'shippingAddress'),
        termsVersion: any(named: 'termsVersion'),
      ),
    );

    Finder submitButton() =>
        find.widgetWithText(ElevatedButton, 'ยืนยันคำสั่งซื้อ');

    CheckoutFlowState flowWith(ManualStopwatch sw) {
      final createdAt = DateTime.utc(2026, 9, 16, 15, 30);
      return CheckoutFlowState(
        reservation: Reservation(
          id: 'r1',
          posterId: 'p1',
          createdAt: createdAt,
          expiresAt: createdAt.add(const Duration(minutes: 30)),
        ),
        posterSnapshot: _poster(),
        stopwatch: sw,
      );
    }

    testWidgets('H1 — through the app\'s own /terms route: the edition and '
        'text the buyer reads are the document termsVersionProvider sends', (
      tester,
    ) async {
      stubCreateOrder();
      const doc = TermsDocument(
        version: 'wired-v3',
        sections: [
          TermsSection(heading: 'WIRED-H1', body: ['WIRED-P1a', 'WIRED-P1b']),
          TermsSection(heading: 'WIRED-H2', body: ['WIRED-P2']),
        ],
      );
      await tester.pumpWidget(
        _harness(
          repository: repository,
          termsDocument: doc,
          realTermsRoute: true,
        ),
      );
      await tester.pump();
      await fillValidForm(tester);

      final link = find.text(AppStrings.checkoutTermsLinkText);
      await scrollToCenter(tester, link);
      await tester.tap(link);
      await tester.pump();
      await tester.pump();

      expect(find.byType(TermsScreen), findsOneWidget);
      expect(find.text('ฉบับที่ wired-v3'), findsOneWidget);
      for (final t in [
        'WIRED-H1',
        'WIRED-P1a',
        'WIRED-P1b',
        'WIRED-H2',
        'WIRED-P2',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }

      await tester.tap(find.byIcon(Icons.arrow_back).last);
      await tester.pump();
      await tester.pump();
      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();

      verify(
        () => repository.createOrder(
          reservationId: 'r1',
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: 'wired-v3',
        ),
      ).called(1);
    });

    testWidgets('E1 — the reservation runs out while /terms is on top: on '
        'return the form is gone, the lost-reservation view stands and nothing '
        'can be ordered', (tester) async {
      stubCreateOrder();
      final sw = ManualStopwatch();
      await tester.pumpWidget(
        _harness(
          repository: repository,
          flow: flowWith(sw),
          realTermsRoute: true,
        ),
      );
      await tester.pump();
      await fillValidForm(tester);
      final link = find.text(AppStrings.checkoutTermsLinkText);
      await scrollToCenter(tester, link);
      await tester.tap(link);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(TermsScreen), findsOneWidget);

      sw.manualElapsed = const Duration(minutes: 31);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      await tester.tap(find.byIcon(Icons.arrow_back).last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(TermsScreen), findsNothing);
      expect(find.byType(CheckoutReservationLostView), findsOneWidget);
      expect(find.text('ยืนยันคำสั่งซื้อ'), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      verifyNeverCreated();
    });

    testWidgets('E2 — the countdown keeps running under /terms: ten minutes '
        'there, the header on return reads 20:xx, not 30:00', (tester) async {
      final sw = ManualStopwatch();
      await tester.pumpWidget(
        _harness(
          repository: repository,
          flow: flowWith(sw),
          realTermsRoute: true,
        ),
      );
      await tester.pump();
      final link = find.text(AppStrings.checkoutTermsLinkText);
      await scrollToCenter(tester, link);
      await tester.tap(link);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      sw.manualElapsed = const Duration(minutes: 10);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byIcon(Icons.arrow_back).last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('30:00'), findsNothing);
      expect(find.textContaining('20:'), findsOneWidget);
    });

    testWidgets('tapping the LABEL ticks the box (not only the box)', (
      tester,
    ) async {
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      final label = find.text(AppStrings.checkoutTermsCheckboxLabel);
      await scrollToCenter(tester, label);
      await tester.tap(label);
      await tester.pump();
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
      await tester.tap(label);
      await tester.pump();
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    });

    testWidgets('while an order is being sent the box and its label are '
        'inert', (tester) async {
      final pending = Completer<Order>();
      when(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      ).thenAnswer((_) => pending.future);
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester);
      await tapSubmit(tester);
      await tester.pump();

      expect(tester.widget<Checkbox>(termsCheckbox).onChanged, isNull);
      await tester.tap(
        find.text(AppStrings.checkoutTermsCheckboxLabel),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(tester.widget<Checkbox>(termsCheckbox).value, isTrue);

      pending.complete(_createdOrder());
      await tester.pump();
      await tester.pump();
    });

    testWidgets('semantics: label and checked state are ONE node; the '
        'message is a live region; the link is a link and 48dp high', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester, accept: false);
      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();
      await scrollToCenter(tester, find.byType(CheckoutTermsAcceptance));

      final box = tester.getSemantics(termsCheckbox).getSemanticsData();
      expect(box.label, contains(AppStrings.checkoutTermsCheckboxLabel));
      // `isFalse` = has a checked state, currently unchecked.
      expect(box.flagsCollection.isChecked, CheckedState.isFalse);
      // The label was merged into the box's node, not left as a second one.
      expect(
        find.bySemanticsLabel(AppStrings.checkoutTermsCheckboxLabel),
        findsOneWidget,
      );

      final message = tester
          .getSemantics(find.text(AppStrings.checkoutTermsRequiredError))
          .getSemanticsData();
      expect(message.flagsCollection.isLiveRegion, isTrue);

      final link = tester.getSemantics(
        find.text(AppStrings.checkoutTermsLinkText),
      );
      expect(link.getSemanticsData().flagsCollection.isLink, isTrue);
      expect(link.rect.height, greaterThanOrEqualTo(48));
      handle.dispose();
    });

    testWidgets('text contrast guideline on the checkout form with the '
        'terms message and badge showing', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester, accept: false);
      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();
      await scrollToCenter(tester, find.byType(CheckoutTermsAcceptance));

      expect(find.text(AppStrings.checkoutTermsRequiredError), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('submitting unticked with a valid address scrolls the '
        'message into view, clear of the sticky button', (tester) async {
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester, accept: false);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 4000));
      await tester.pump();
      expect(
        tester.getRect(find.byType(CheckoutTermsAcceptance)).top,
        greaterThan(600),
        reason: 'precondition: the terms card starts below the fold',
      );

      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final message = tester.getRect(
        find.text(AppStrings.checkoutTermsRequiredError),
      );
      expect(message.top, greaterThanOrEqualTo(0));
      expect(
        message.bottom,
        lessThanOrEqualTo(tester.getRect(submitButton()).top),
      );
    });

    testWidgets('closed world: the address form holds no consent control of '
        'any kind, and the page has no Switch or Radio at all', (tester) async {
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();

      final form = find.byType(CheckoutAddressForm);
      // `find.byType(Radio)` matches only `Radio<dynamic>` exactly, so a
      // `Radio<String>` slips past it; a predicate with `is` catches every
      // type argument (and `RadioListTile<T>` builds a `Radio<T>`).
      final anyRadio = find.byWidgetPredicate((Widget w) => w is Radio);
      final anyRadioTile = find.byWidgetPredicate(
        (Widget w) => w is RadioListTile,
      );
      for (final (String name, Finder finder) in <(String, Finder)>[
        ('Checkbox', find.byType(Checkbox)),
        ('CheckboxListTile', find.byType(CheckboxListTile)),
        ('Switch', find.byType(Switch)),
        ('SwitchListTile', find.byType(SwitchListTile)),
        ('Radio<T>', anyRadio),
        ('RadioListTile<T>', anyRadioTile),
      ]) {
        expect(
          find.descendant(of: form, matching: finder),
          findsNothing,
          reason: '$name inside the address form',
        );
      }
      expect(find.byType(Switch), findsNothing);
      expect(anyRadio, findsNothing);
    });
  });

  group('CheckoutReservationLost', () {
    testWidgets('409 RESERVATION_NOT_ACTIVE with expired_at shows the '
        '"หมดเวลาแล้ว" message and a way back to the poster', (tester) async {
      when(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      ).thenThrow(
        OrderException.fromEnvelope(
          backendEnvelopeFixture(
            code: 'RESERVATION_NOT_ACTIVE',
            details: [
              {'field': 'expired_at', 'message': '2026-09-16T09:00:00Z'},
            ],
          ),
        ),
      );

      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester);
      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();

      expect(
        find.text('การจองหมดเวลาแล้ว ถ้ายังว่างกดซื้อเลยใหม่ได้'),
        findsOneWidget,
      );
      expect(find.text('กลับไปหน้าโปสเตอร์'), findsOneWidget);
    });
  });

  group('CheckoutFailed — 422', () {
    testWidgets('renders the fixed Thai copy, never the English validator '
        'prose, and leaves the form on screen', (tester) async {
      when(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      ).thenThrow(
        OrderException.fromEnvelope(
          backendEnvelopeFixture(
            code: 'VALIDATION_ERROR',
            message: 'ข้อมูลที่ส่งมาไม่ถูกต้อง',
            details: [
              {
                'field': 'shipping_address.postal_code',
                'message': 'ensure this value has at most 10 characters',
              },
            ],
          ),
        ),
      );

      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();
      await fillValidForm(tester);
      await tapSubmit(tester);
      await tester.pump();
      await tester.pump();

      expect(find.text('กรุณาตรวจสอบข้อมูลที่อยู่อีกครั้ง'), findsOneWidget);
      expect(find.textContaining('ensure this value'), findsNothing);
      // Form is still there — a retry is possible without re-navigating.
      expect(find.byType(TextFormField), findsNWidgets(7));

      // F5 — the backend reported `shipping_address.postal_code` (the
      // nested form field), which `OrderException.validationFields` must
      // strip down to `postal_code` for `CheckoutAddressForm` to actually
      // highlight the right box. Field order in `fillValidForm`/the form
      // itself: 0 name, 1 phone, 2 address line, 3 sub-district, 4
      // district, 5 province, 6 postal code.
      // `TextFormField` doesn't expose `decoration` itself (it builds a
      // `TextField` internally via `FormField`'s builder), and under
      // Material 3 `InputDecorator` never falls back to the plain
      // `InputDecoration.border` — it resolves `enabledBorder` (unfocused,
      // no error, which is every field's state here) instead. Read that off
      // the rendered `InputDecorator`, one per `TextFormField` ancestor, in
      // the same on-screen order, so this asserts what Flutter actually
      // paints rather than a decoration field it may ignore.
      final formFields = find.byType(TextFormField);
      OutlineInputBorder borderOf(int index) =>
          tester
                  .widget<InputDecorator>(
                    find.descendant(
                      of: formFields.at(index),
                      matching: find.byType(InputDecorator),
                    ),
                  )
                  .decoration
                  .enabledBorder!
              as OutlineInputBorder;

      expect(borderOf(6).borderSide.color, AppColors.accentRed);
      // Negative control — every other field must stay un-highlighted, or
      // this would just be "some border turned red somewhere".
      for (final i in [0, 1, 2, 3, 4, 5]) {
        expect(
          borderOf(i).borderSide.color,
          isNot(AppColors.accentRed),
          reason: 'field $i lit up red for a 422 that only named postal_code',
        );
      }
    });
  });

  group('B9-1 — leaving /checkout (B8-3)', () {
    /// Lands on `/checkout` *pushed* over the origin route, the way the
    /// app reaches it from SCR-05 (`context.push`), with the real observer.
    Future<({GoRouter router, ProviderContainer container})> pumpPushed(
      WidgetTester tester,
    ) async {
      late GoRouter router;
      await tester.pumpWidget(
        _pushedHarness(repository: repository, onRouter: (r) => router = r),
      );
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );

      router.push(AppRoutes.checkoutPath);
      // Not `pumpAndSettle()` — the screen's countdown `Timer.periodic`
      // never settles; let the push transition run out explicitly.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(router.state.uri.toString(), AppRoutes.checkoutPath);
      expect(container.read(checkoutFlowProvider), isNotNull);
      return (router: router, container: container);
    }

    Future<void> expectLeft(
      WidgetTester tester,
      ({GoRouter router, ProviderContainer container}) app,
    ) async {
      // The observer clears the flow one event-loop turn after `didPop`/`didRemove`.
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      expect(find.byType(CheckoutScreen), findsNothing);
      expect(find.text('ORIGIN_STUB'), findsOneWidget);
      expect(app.router.state.uri.toString(), '/');
      expect(
        app.container.read(checkoutFlowProvider),
        isNull,
        reason: 'CheckoutFlowObserver did not clear the flow on this pop',
      );
    }

    testWidgets('(a) the header back button pops the route and the flow is '
        'cleared by the observer', (tester) async {
      final app = await pumpPushed(tester);

      final back = find.byTooltip(AppStrings.checkoutBackButtonTooltip);
      expect(back, findsOneWidget);
      await tester.tap(back);

      await expectLeft(tester, app);
    });

    testWidgets('(b) system back — `handlePopRoute()`, the same path '
        'KEYCODE_BACK / the back gesture take — pops the route too', (
      tester,
    ) async {
      final app = await pumpPushed(tester);

      await tester.binding.handlePopRoute();

      expect(tester.takeException(), isNull);
      await expectLeft(tester, app);
    });

    var createOrderCalls = 0;
    setUp(() => createOrderCalls = 0);

    // SCR-07 gap 1 (INF-56) — ADR-0037 A6-D1: while `POST /orders` is in
    // flight the buyer can still leave (B9 / B8-3), and the response that
    // lands on the dead screen must neither throw nor resurrect the flow.
    Future<({GoRouter router, ProviderContainer container})>
    pumpPushedSubmitting(WidgetTester tester, Completer<Order> inFlight) async {
      when(
        () => repository.createOrder(
          reservationId: any(named: 'reservationId'),
          shippingAddress: any(named: 'shippingAddress'),
          termsVersion: any(named: 'termsVersion'),
        ),
      ).thenAnswer((_) {
        createOrderCalls++;
        return inFlight.future;
      });
      final app = await pumpPushed(tester);
      await fillValidForm(tester);
      await tapSubmit(tester);
      await tester.pump();
      expect(createOrderCalls, 1);
      // Really submitting: the CTA shows its busy state, not the label.
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      return app;
    }

    Order lateOrder() => Order(
      id: 'o1',
      orderNo: 'PN-260916-0001',
      posterId: 'p1',
      status: OrderStatus.awaitingPayment,
      itemPrice: '450.00',
      shippingFee: '0.00',
      totalAmount: '450.00',
      itemTitle: 'Blade Runner',
      createdAt: DateTime.utc(2026, 9, 16),
    );

    Future<void> expectLateResponseHarmless(
      WidgetTester tester,
      ({GoRouter router, ProviderContainer container}) app,
      Completer<Order> inFlight,
      void Function() complete,
    ) async {
      await expectLeft(tester, app);
      complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(tester.takeException(), isNull);
      expect(app.container.read(checkoutFlowProvider), isNull);
      expect(find.byType(CheckoutScreen), findsNothing);
      expect(find.text('ORIGIN_STUB'), findsOneWidget);
      expect(createOrderCalls, 1, reason: 'the late response must not re-POST');
    }

    testWidgets('R-4 (a) while submitting, the header back button is still '
        'tappable and pops; the late 201 is harmless', (tester) async {
      final inFlight = Completer<Order>();
      final app = await pumpPushedSubmitting(tester, inFlight);

      final back = find.byTooltip(AppStrings.checkoutBackButtonTooltip);
      expect(back, findsOneWidget);
      await tester.tap(back);

      await expectLateResponseHarmless(
        tester,
        app,
        inFlight,
        () => inFlight.complete(lateOrder()),
      );
    });

    testWidgets('R-4 (b) while submitting, system back pops; the late '
        'failure is harmless', (tester) async {
      final inFlight = Completer<Order>();
      final app = await pumpPushedSubmitting(tester, inFlight);

      await tester.binding.handlePopRoute();

      await expectLateResponseHarmless(
        tester,
        app,
        inFlight,
        () => inFlight.completeError(
          const OrderException(code: 'RESERVATION_NOT_ACTIVE'),
        ),
      );
    });

    testWidgets('(c) the route is genuinely poppable: `ModalRoute.'
        'popDisposition` reads `pop` and the one `PopScope` around the '
        'Scaffold has `canPop: true` — no confirm dialog stands in the way', (
      tester,
    ) async {
      await pumpPushed(tester);

      // Read off the live route, not the widget: this is the value the
      // navigator actually consults on a back press.
      final route = ModalRoute.of(tester.element(find.byType(Scaffold)))!;
      expect(route.popDisposition, RoutePopDisposition.pop);

      // `find.byType(PopScope)` would look for `PopScope<dynamic>` and miss
      // the `PopScope<Object?>` an untyped constructor call produces.
      final popScopes = find.ancestor(
        of: find.byType(Scaffold),
        matching: find.byWidgetPredicate((w) => w is PopScope),
      );
      expect(popScopes, findsOneWidget);
      expect((tester.widget(popScopes) as PopScope).canPop, isTrue);
      // Negative: nothing intercepts the pop to show a dialog.
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('AC-B9-3 — the form renders the theme\'s input tokens', () {
    testWidgets('every field paints `inputFill` and a `inputBorder` outline '
        '— read off what is rendered, not off `InputDecoration.border`', (
      tester,
    ) async {
      await tester.pumpWidget(_harness(repository: repository));
      await tester.pump();

      final formFields = find.byType(TextFormField);
      expect(formFields, findsNWidgets(7));

      for (int i = 0; i < 7; i++) {
        // 1. The decoration `TextField` hands to `InputDecorator` *after*
        //    `applyDefaults(theme)` — the theme's values are already merged
        //    in here, and `enabledBorder` is the one Material 3 resolves for
        //    an unfocused, error-free field (SCR-02 N-1: `border:` is not).
        final decorator = tester.widget<InputDecorator>(
          find.descendant(
            of: formFields.at(i),
            matching: find.byType(InputDecorator),
          ),
        );
        final decoration = decorator.decoration;
        expect(decoration.filled, isTrue, reason: 'field $i is not filled');
        expect(
          decoration.fillColor,
          AppColors.inputFill,
          reason: 'field $i fill is not the theme token',
        );
        final enabled = decoration.enabledBorder;
        expect(enabled, isA<OutlineInputBorder>(), reason: 'field $i');
        expect(
          (enabled! as OutlineInputBorder).borderSide.color,
          AppColors.inputBorder,
          reason: 'field $i resting border is not the theme token',
        );
        // Negative: the pre-B9 white fill / grey border must be gone.
        expect(decoration.fillColor, isNot(AppColors.white));
        expect(enabled.borderSide.color, isNot(AppColors.borderMuted));

        // 2. What `InputDecorator` actually painted: its private
        //    `_BorderContainer` carries the resolved `border` and
        //    `fillColor` that `CustomPaint`s the box. Reached by type name
        //    + dynamic member access because the class is private to
        //    Flutter — if Flutter renames it this fails loudly (the
        //    `findsOneWidget` below), never silently.
        final painted = find.descendant(
          of: formFields.at(i),
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_BorderContainer',
          ),
        );
        expect(painted, findsOneWidget, reason: 'field $i');
        final dynamic container = tester.widget(painted);
        expect(container.fillColor, AppColors.inputFill, reason: 'field $i');
        expect(
          (container.border as OutlineInputBorder).borderSide.color,
          AppColors.inputBorder,
          reason: 'field $i',
        );
      }
    });
  });
}
