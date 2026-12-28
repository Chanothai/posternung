// SCR-08 C2 — "ฉันโอนแล้ว" on the payment page and everything it leads to,
// under the app's real theme (`routedApp` installs `AppTheme.dark()`).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_payment_status.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/core/theme/app_colors.dart';
import 'package:posternung/core/widgets/orders_support_notice.dart';
import 'package:posternung/features/payment/domain/entities/order_payment.dart';
import 'package:posternung/features/payment/presentation/screens/order_payment_screen.dart';

import '../../../../support/backend_envelope_fixture.dart';
import '../../../../support/payment_fixtures.dart';
import '../../../../support/payment_harness.dart';
import '../../../../support/router_harness.dart';

void main() {
  late PaymentHarness harness;
  setUp(() => harness = PaymentHarness());

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      harness.scope(
        routedApp(
          routes: routesHosting(const OrderPaymentScreen(orderId: 'o1')),
        ),
      ),
    );
    // A payable page owns a `Timer.periodic`: pump by hand.
    await tester.pump();
    await tester.pump();
  }

  Future<void> settleFrames(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  final claimButton = find.byType(ElevatedButton);
  final claimLabel = find.text(AppStrings.paymentClaimCta);

  Future<void> tapClaim(WidgetTester tester) async {
    await tester.ensureVisible(claimButton);
    await tester.pump(); // `ensureVisible` scrolls on the NEXT frame
    await tester.tap(claimButton);
    await tester.pump();
  }

  void expectNoAccountOnScreen() {
    for (final secret in [
      bankSetA.accountNo,
      bankSetA.accountName,
      bankSetA.bankName,
      '111-1-11111-1',
    ]) {
      expect(find.textContaining(secret), findsNothing, reason: secret);
    }
  }

  void expectNoClaimAnywhere() {
    // Some faces have their own outlined CTA (retry, "ไปที่คำสั่งซื้อ"); the
    // claim is the one `ElevatedButton`, and its words are on no other
    // button.
    expect(claimButton, findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(
      find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is OutlinedButton || w is TextButton,
        ),
        matching: claimLabel,
      ),
      findsNothing,
    );
    // The word is only ever the button's — the overdue sentence is the one
    // other place that names it, and these faces are not that one.
    expect(claimLabel, findsNothing);
  }

  OrderPayment overdue() =>
      orderPaymentFixture(isPaymentOverdue: true, bankTransfer: null);

  group('where the button is (A12-D3, AC-5, AC-7)', () {
    testWidgets('payable: one "ฉันโอนแล้ว" button, ready, under the account', (
      tester,
    ) async {
      harness.answerWith(orderPaymentFixture());
      await pump(tester);

      expect(claimButton, findsOneWidget);
      expect(
        find.descendant(of: claimButton, matching: claimLabel),
        findsOneWidget,
      );
      expect(tester.widget<ElevatedButton>(claimButton).onPressed, isNotNull);
      expect(find.text(bankSetA.accountName), findsOneWidget);
      expect(
        find.descendant(
          of: claimButton,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
    });

    testWidgets('🔴 AC-5 mutation (hide the button on the overdue page): the '
        'server says overdue — no account, but the button and LINE are there', (
      tester,
    ) async {
      harness.answerWith(overdue());
      await pump(tester);

      expect(find.text(AppStrings.paymentOverdueNotice), findsOneWidget);
      expect(
        find.descendant(of: claimButton, matching: claimLabel),
        findsOneWidget,
      );
      expect(tester.widget<ElevatedButton>(claimButton).onPressed, isNotNull);
      expect(find.byType(OrdersSupportNotice), findsOneWidget);
      expectNoAccountOnScreen();
    });

    testWidgets('the overdue button sits ABOVE the LINE notice, not after it', (
      tester,
    ) async {
      harness.answerWith(overdue());
      await pump(tester);
      expect(
        tester.getTopLeft(claimButton).dy,
        lessThan(tester.getTopLeft(find.byType(OrdersSupportNotice)).dy),
      );
    });

    // Closed over every face the page has: each of these must have NO claim.
    final noButton = <String, OrderPayment>{
      'no account configured (bank_transfer null)': orderPaymentFixture(
        bankTransfer: null,
      ),
      'PAYMENT_REVIEW': orderPaymentFixture(
        status: OrderStatus.paymentReview,
        paymentStatus: OrderPaymentStatus.claimed,
        bankTransfer: null,
      ),
      '🔴 AC-7 mutation (button in CANCELLED) — rejected': orderPaymentFixture(
        status: OrderStatus.cancelled,
        paymentStatus: OrderPaymentStatus.rejected,
        cancellationReason: 'ยอดไม่ตรง',
        bankTransfer: null,
      ),
      '🔴 AC-7 mutation (button in CANCELLED) — cancelled otherwise':
          orderPaymentFixture(
            status: OrderStatus.cancelled,
            bankTransfer: null,
          ),
      'CANCELLED, payment verified': orderPaymentFixture(
        status: OrderStatus.cancelled,
        paymentStatus: OrderPaymentStatus.verified,
        bankTransfer: null,
      ),
      'AWAITING_SHIPMENT': orderPaymentFixture(
        status: OrderStatus.awaitingShipment,
        paymentStatus: OrderPaymentStatus.verified,
        bankTransfer: null,
      ),
      'SHIPPED': orderPaymentFixture(
        status: OrderStatus.shipped,
        bankTransfer: null,
      ),
      'COMPLETED': orderPaymentFixture(
        status: OrderStatus.completed,
        bankTransfer: null,
      ),
      'REFUNDED, payment rejected': orderPaymentFixture(
        status: OrderStatus.refunded,
        paymentStatus: OrderPaymentStatus.rejected,
        bankTransfer: null,
      ),
      'DISPUTED': orderPaymentFixture(
        status: OrderStatus.disputed,
        bankTransfer: null,
      ),
      'a status this build does not know': orderPaymentFixture(
        status: null,
        isPaymentOverdue: true,
        bankTransfer: null,
      ),
    };
    for (final entry in noButton.entries) {
      testWidgets('no button: ${entry.key}', (tester) async {
        harness.answerWith(entry.value);
        await pump(tester);
        expectNoClaimAnywhere();
      });
    }

    testWidgets('no button on 404, on 503, on a failed first load, while '
        'loading, or on the "checking" face', (tester) async {
      Future<void> check(Future<OrderPayment> Function() answer) async {
        harness.answer(answer);
        await pump(tester);
        expectNoClaimAnywhere();
        await tester.pumpWidget(const SizedBox());
      }

      await check(
        () async => throw const OrderException(code: 'ORDER_NOT_FOUND'),
      );
      await check(
        () async => throw const OrderException(
          code: 'PAYMENT_DESTINATION_NOT_CONFIGURED',
        ),
      );
      await check(
        () async => throw const OrderException(code: 'network_error'),
      );
      final never = Completer<OrderPayment>();
      await check(() => never.future);

      // Checking: a payable page whose reload failed.
      var n = 0;
      harness.answer(() async {
        if (++n == 1) return orderPaymentFixture();
        throw const OrderException(code: 'network_error');
      });
      await pump(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settleFrames(tester);
      expect(find.text(AppStrings.paymentCheckingNotice), findsOneWidget);
      expectNoClaimAnywhere();
    });
  });

  group('pressing it', () {
    testWidgets('🔴 200: the claim\'s own answer becomes the page at once — '
        'under review, the approved sentence, LINE, no account, no button — '
        'with no second GET', (tester) async {
      harness.answerWith(orderPaymentFixture());
      harness.claimAnswerWith(claimedFixture());
      await pump(tester);

      await tapClaim(tester);
      await settleFrames(tester);

      expect(harness.claimCalls, 1);
      expect(harness.calls, 1, reason: 'the claim answered; no GET follows');
      expect(find.text('รอตรวจสอบการชำระเงิน'), findsOneWidget);
      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
      expect(find.byType(OrdersSupportNotice), findsOneWidget);
      expectNoAccountOnScreen();
      expect(find.text(AppStrings.paymentCountdownLabel), findsNothing);
      expectNoClaimAnywhere();
    });

    testWidgets('200 from the OVERDUE page: the same review face (A12-D3)', (
      tester,
    ) async {
      harness.answerWith(overdue());
      harness.claimAnswerWith(claimedFixture());
      await pump(tester);
      await tapClaim(tester);
      await settleFrames(tester);

      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
      expect(find.text(AppStrings.paymentOverdueNotice), findsNothing);
      expectNoClaimAnywhere();
    });

    testWidgets('🔴 mutation (button pressable while sending): "กำลังแจ้ง" has '
        'no onPressed and a spinner; more taps send nothing', (tester) async {
      final answer = Completer<OrderPayment>();
      harness.answerWith(orderPaymentFixture());
      harness.claimAnswer(() => answer.future);
      await pump(tester);

      await tapClaim(tester);
      await tester.pump();

      expect(tester.widget<ElevatedButton>(claimButton).onPressed, isNull);
      expect(
        find.descendant(
          of: claimButton,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: claimButton, matching: claimLabel),
        findsOneWidget,
        reason: 'same label, no new wording',
      );
      await tester.tap(claimButton, warnIfMissed: false);
      await tester.tap(claimButton, warnIfMissed: false);
      await tester.pump();
      expect(harness.claimCalls, 1);
      // The page is still the payable page while the claim is out.
      expect(find.text(bankSetA.accountName), findsOneWidget);

      answer.complete(claimedFixture());
      await settleFrames(tester);
      expect(harness.claimCalls, 1);
      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
    });

    testWidgets('🔴 mutation (a stale GET paints over the claim): a reload '
        'sent before the claim, answered after it, leaves the page under '
        'review', (tester) async {
      final stale = Completer<OrderPayment>();
      var n = 0;
      harness.answer(() {
        if (++n == 1) return Future.value(orderPaymentFixture());
        return stale.future; // the reload on coming back: slow
      });
      harness.claimAnswerWith(claimedFixture());
      await pump(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(); // the reload is out
      await tapClaim(tester);
      await settleFrames(tester);
      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);

      stale.complete(orderPaymentFixture()); // "pay now", as it was
      await settleFrames(tester);

      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
      expectNoAccountOnScreen();
      expectNoClaimAnywhere();
    });

    testWidgets('L-9: a reload that fails AFTER the claim keeps the review '
        'page and tells the buyer with the existing SnackBar', (tester) async {
      var n = 0;
      harness.answer(() {
        if (++n == 1) return Future.value(orderPaymentFixture());
        return Future.error(const OrderException(code: 'network_error'));
      });
      harness.claimAnswerWith(claimedFixture());
      await pump(tester);
      await tapClaim(tester);
      await settleFrames(tester);
      expect(find.byType(SnackBar), findsNothing);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settleFrames(tester);

      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(AppStrings.paymentErrorTitle),
        ),
        findsOneWidget,
      );
      expectNoAccountOnScreen();
      expectNoClaimAnywhere();
    });

    testWidgets('🔴 mutation (no reload on 409): 409 reloads and shows what '
        'the order really is', (tester) async {
      var reads = 0;
      harness.answer(() async {
        reads++;
        return reads == 1
            ? orderPaymentFixture()
            : orderPaymentFixture(
                status: OrderStatus.cancelled,
                bankTransfer: null,
              );
      });
      harness.claimFails('ORDER_TRANSITION_NOT_ALLOWED');
      await pump(tester);

      await tapClaim(tester);
      await settleFrames(tester);

      expect(harness.calls, 2, reason: 'the reload');
      expect(find.text('ยกเลิกแล้ว'), findsOneWidget);
      expectNoAccountOnScreen();
      expectNoClaimAnywhere();
      // The generic failure line is not shown: this was an answer.
      expect(find.text(AppStrings.paymentClaimFailed), findsNothing);
    });

    testWidgets('429: the approved sentence, the button is back and works '
        'again', (tester) async {
      harness.answerWith(orderPaymentFixture());
      harness.claimFails('PAYMENT_CLAIM_RATE_LIMITED');
      await pump(tester);

      await tapClaim(tester);
      await settleFrames(tester);

      expect(find.text('คุณกดถี่เกินไป กรุณารอสักครู่'), findsOneWidget);
      expect(find.text(AppStrings.paymentClaimFailed), findsNothing);
      expect(tester.widget<ElevatedButton>(claimButton).onPressed, isNotNull);
      expect(find.text(bankSetA.accountName), findsOneWidget);

      harness.claimAnswerWith(claimedFixture());
      await tapClaim(tester);
      await settleFrames(tester);
      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
      expect(find.text('คุณกดถี่เกินไป กรุณารอสักครู่'), findsNothing);
    });

    testWidgets('404: the "not found" face, no account, no button', (
      tester,
    ) async {
      harness.answerWith(orderPaymentFixture());
      harness.claimFails('ORDER_NOT_FOUND');
      await pump(tester);

      await tapClaim(tester);
      await settleFrames(tester);

      expect(find.text(AppStrings.paymentNotFoundTitle), findsOneWidget);
      expect(find.byType(OrdersSupportNotice), findsOneWidget);
      expectNoAccountOnScreen();
      expectNoClaimAnywhere();
    });

    testWidgets('network down / 5xx: says it did not go through, keeps the '
        'account on screen, and pressing again is possible (and safe)', (
      tester,
    ) async {
      harness.answerWith(orderPaymentFixture());
      await pump(tester);

      for (final code in ['network_error', 'server_error']) {
        harness.claimFails(code);
        await tapClaim(tester);
        await settleFrames(tester);
        expect(
          find.text(AppStrings.paymentClaimFailed),
          findsOneWidget,
          reason: code,
        );
        expect(tester.widget<ElevatedButton>(claimButton).onPressed, isNotNull);
        expect(find.text(bankSetA.accountName), findsOneWidget);
      }
      expect(harness.claimCalls, 2);

      harness.claimAnswerWith(claimedFixture());
      await tapClaim(tester);
      await settleFrames(tester);
      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
      expect(find.text(AppStrings.paymentClaimFailed), findsNothing);
    });

    testWidgets('a failed claim on the OVERDUE page keeps that page and its '
        'button', (tester) async {
      harness.answerWith(overdue());
      harness.claimFails('network_error');
      await pump(tester);
      await tapClaim(tester);
      await settleFrames(tester);

      expect(find.text(AppStrings.paymentClaimFailed), findsOneWidget);
      expect(find.text(AppStrings.paymentOverdueNotice), findsOneWidget);
      expect(tester.widget<ElevatedButton>(claimButton).onPressed, isNotNull);
    });

    testWidgets('no failure text carries a server message or the account', (
      tester,
    ) async {
      harness.answerWith(orderPaymentFixture());
      harness.claimAnswer(
        () async => throw OrderException.fromEnvelope(
          backendEnvelopeFixture(
            code: 'PAYMENT_CLAIM_RATE_LIMITED',
            message: 'ข้อความของ server ที่ไม่ควรขึ้นจอ',
            statusCode: 429,
          ),
        ),
      );
      await pump(tester);
      await tapClaim(tester);
      await settleFrames(tester);
      expect(find.text('คุณกดถี่เกินไป กรุณารอสักครู่'), findsOneWidget);
      expect(find.textContaining('ข้อความของ server'), findsNothing);
    });
  });

  group('🔴 AC-7: a rejected payment', () {
    testWidgets('the A7-D7 badge, the shop\'s reason EXACTLY as sent, LINE — '
        'and nothing to pay or claim with', (tester) async {
      const reason =
          'Amount mismatch (฿1,200 ≠ ฿1,250) — please transfer '
          'again';
      harness.answerWith(
        orderPaymentFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
          cancellationReason: reason,
          bankTransfer: null,
        ),
      );
      await pump(tester);

      expect(find.text('การชำระเงินถูกปฏิเสธ'), findsOneWidget);
      expect(find.text('เหตุผล: $reason'), findsOneWidget);
      expect(find.byType(OrdersSupportNotice), findsOneWidget);
      expect(find.text('PN-261225-0001'), findsOneWidget);
      expectNoAccountOnScreen();
      expect(find.text(AppStrings.paymentCountdownLabel), findsNothing);
      expectNoClaimAnywhere();
    });

    testWidgets('🔴 mutation (translate the reason): a machine-looking '
        'reason is shown as written, not mapped to words of ours', (
      tester,
    ) async {
      harness.answerWith(
        orderPaymentFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
          cancellationReason: 'SLIP_UNREADABLE',
          bankTransfer: null,
        ),
      );
      await pump(tester);
      expect(find.text('เหตุผล: SLIP_UNREADABLE'), findsOneWidget);
    });

    testWidgets('🔴 mutation (trim / reflow the reason): what the shop typed '
        'is what is drawn, spaces and all', (tester) async {
      const reason = '  โอนใหม่อีกครั้ง  ';
      harness.answerWith(
        orderPaymentFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
          cancellationReason: reason,
          bankTransfer: null,
        ),
      );
      await pump(tester);
      expect(find.text('เหตุผล: $reason'), findsOneWidget);
    });

    testWidgets('no reason (null or blank): the badge and LINE only, no '
        'empty "เหตุผล:" line', (tester) async {
      for (final reason in [null, '', '   ']) {
        harness.answerWith(
          orderPaymentFixture(
            status: OrderStatus.cancelled,
            paymentStatus: OrderPaymentStatus.rejected,
            cancellationReason: reason,
            bankTransfer: null,
          ),
        );
        await pump(tester);
        expect(find.text('การชำระเงินถูกปฏิเสธ'), findsOneWidget);
        expect(find.textContaining('เหตุผล'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets(
      '🔴 a CANCELLED order whose payment was NOT rejected never says '
      '"rejected" and never shows a reason it carries',
      (tester) async {
        harness.answerWith(
          orderPaymentFixture(
            status: OrderStatus.cancelled,
            paymentStatus: OrderPaymentStatus.claimed,
            cancellationReason: 'ตัวแทนยกเลิก',
            bankTransfer: null,
          ),
        );
        await pump(tester);
        expect(find.text('ยกเลิกแล้ว'), findsOneWidget);
        expect(find.text('การชำระเงินถูกปฏิเสธ'), findsNothing);
        expect(find.textContaining('ตัวแทนยกเลิก'), findsNothing);
        expect(find.textContaining('เหตุผล'), findsNothing);
      },
    );
  });

  group('🔴 critic round 2 (N-2, N-3, N-7) at the screen', () {
    testWidgets('N-2 "ลองใหม่" on the first load\'s error face shows that '
        'something is happening, and the retry cannot be pressed again', (
      tester,
    ) async {
      final retryAnswer = Completer<OrderPayment>();
      var n = 0;
      harness.answer(() {
        if (++n == 1) {
          return Future.error(const OrderException(code: 'network_error'));
        }
        return retryAnswer.future;
      });
      await pump(tester);
      expect(find.text(AppStrings.paymentErrorTitle), findsOneWidget);

      await tester.tap(find.text(AppStrings.ordersErrorRetryCta));
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(AppStrings.paymentErrorTitle), findsNothing);
      expect(find.text(AppStrings.ordersErrorRetryCta), findsNothing);
      expect(harness.calls, 2);

      retryAnswer.complete(orderPaymentFixture());
      await settleFrames(tester);
      expect(find.text(bankSetA.accountName), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('N-2 and when the retry fails again, the error face is back '
        'with its button', (tester) async {
      harness.answer(
        () => Future.error(const OrderException(code: 'network_error')),
      );
      await pump(tester);
      await tester.tap(find.text(AppStrings.ordersErrorRetryCta));
      await settleFrames(tester);
      expect(find.text(AppStrings.paymentErrorTitle), findsOneWidget);
      expect(find.text(AppStrings.ordersErrorRetryCta), findsOneWidget);
      expect(harness.calls, 2);
    });

    for (final code in [
      'ORDER_NOT_FOUND',
      'PAYMENT_DESTINATION_NOT_CONFIGURED',
    ]) {
      testWidgets('N-3 after a $code, a reload in flight does not flash the '
          'old account back', (tester) async {
        final third = Completer<OrderPayment>();
        var n = 0;
        harness.answer(() {
          n++;
          if (n == 1) return Future.value(orderPaymentFixture());
          if (n == 2) return Future.error(OrderException(code: code));
          return third.future;
        });
        await pump(tester);
        expect(find.text(bankSetA.accountName), findsOneWidget);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await settleFrames(tester);
        expectNoAccountOnScreen();
        final faceBefore = find.byType(OrdersSupportNotice);
        expect(faceBefore, findsOneWidget);

        // A second reload, still on its way.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(harness.calls, 3);
        expectNoAccountOnScreen();
        expectNoClaimAnywhere();

        third.complete(orderPaymentFixture());
        await settleFrames(tester);
        expect(find.text(bankSetA.accountName), findsOneWidget);
      });
    }

    testWidgets('N-7 the "checking" face\'s own retry greys out while its '
        'request is out — no second ask', (tester) async {
      final retryAnswer = Completer<OrderPayment>();
      var n = 0;
      harness.answer(() {
        n++;
        if (n == 1) return Future.value(orderPaymentFixture());
        if (n == 2) {
          return Future.error(const OrderException(code: 'network_error'));
        }
        return retryAnswer.future;
      });
      await pump(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settleFrames(tester);
      expect(find.text(AppStrings.paymentCheckingNotice), findsOneWidget);

      await tester.tap(find.text(AppStrings.ordersErrorRetryCta));
      await tester.pump();
      expect(harness.calls, 3);
      final retry = find.ancestor(
        of: find.text(AppStrings.ordersErrorRetryCta),
        matching: find.byWidgetPredicate((w) => w is OutlinedButton),
      );
      expect(tester.widget<OutlinedButton>(retry).onPressed, isNull);
      await tester.tap(
        find.text(AppStrings.ordersErrorRetryCta),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(harness.calls, 3);

      retryAnswer.complete(orderPaymentFixture());
      await settleFrames(tester);
      expect(find.text(bankSetA.accountName), findsOneWidget);
    });
  });

  group('under the app theme (AppTheme.dark), not ThemeData() defaults', () {
    testWidgets('the button is the accent pill and meets the 48 dp target', (
      tester,
    ) async {
      harness.answerWith(orderPaymentFixture());
      await pump(tester);
      await tester.ensureVisible(claimButton);
      await tester.pump();

      final material = tester.widget<Material>(
        find.descendant(of: claimButton, matching: find.byType(Material)).first,
      );
      expect(material.color, AppColors.accent);
      expect(material.shape, isA<StadiumBorder>());
      expect(tester.getSize(claimButton).height, greaterThanOrEqualTo(48));
    });

    testWidgets('a failure line is painted in the error colour, and is a '
        'live region for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      harness.answerWith(orderPaymentFixture());
      harness.claimFails('PAYMENT_CLAIM_RATE_LIMITED');
      await pump(tester);
      await tapClaim(tester);
      await settleFrames(tester);

      final text = tester.widget<Text>(
        find.text('คุณกดถี่เกินไป กรุณารอสักครู่'),
      );
      expect(text.style!.color, AppColors.accentRed);
      expect(
        tester
            .getSemantics(find.text('คุณกดถี่เกินไป กรุณารอสักครู่'))
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      handle.dispose();
    });
  });

  group('320 px wide at 2.0x text: nothing overflows, the button is whole', () {
    Future<void> small(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
    }

    Future<void> expectButtonUsable(WidgetTester tester) async {
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(claimButton);
      await tester.pump();
      expect(claimLabel, findsOneWidget);
      final rect = tester.getRect(claimButton);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
    }

    testWidgets('payable', (tester) async {
      await small(tester);
      harness.answerWith(orderPaymentFixture());
      await pump(tester);
      await expectButtonUsable(tester);
    });

    testWidgets('overdue', (tester) async {
      await small(tester);
      harness.answerWith(overdue());
      await pump(tester);
      await expectButtonUsable(tester);
    });

    testWidgets('sending (spinner beside the label)', (tester) async {
      await small(tester);
      harness.answerWith(orderPaymentFixture());
      harness.claimAnswer(() => Completer<OrderPayment>().future);
      await pump(tester);
      await tapClaim(tester);
      await tester.pump();
      await expectButtonUsable(tester);
    });

    testWidgets('failed (message above the button)', (tester) async {
      await small(tester);
      harness.answerWith(overdue());
      harness.claimFails('PAYMENT_CLAIM_RATE_LIMITED');
      await pump(tester);
      await tapClaim(tester);
      await settleFrames(tester);
      await expectButtonUsable(tester);
      expect(find.text(AppStrings.paymentClaimRateLimited), findsOneWidget);
    });

    testWidgets('rejected with a long reason', (tester) async {
      await small(tester);
      harness.answerWith(
        orderPaymentFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
          cancellationReason: 'ยอดโอนไม่ตรงกับยอดคำสั่งซื้อ ' * 6,
          bankTransfer: null,
        ),
      );
      await pump(tester);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('เหตุผล: ยอดโอนไม่ตรง'), findsOneWidget);
    });
  });

  group('🔴 H-1 at the screen', () {
    testWidgets('P1: claim out, a reload sent after it answers "pay now" '
        'first, then the claim answers 200 — the page ends UNDER REVIEW, '
        'with no account on it', (tester) async {
      final claim = Completer<OrderPayment>();
      harness.answerWith(orderPaymentFixture());
      harness.claimAnswer(() => claim.future);
      await pump(tester);

      await tapClaim(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(harness.calls, 2);

      claim.complete(claimedFixture());
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
      expect(find.textContaining(bankSetA.accountNo), findsNothing);
    });

    testWidgets('P5: the checking face keeps asking until it gets an answer '
        '— a dropped answer does not leave it loading for good', (
      tester,
    ) async {
      final claim = Completer<OrderPayment>();
      final third = Completer<OrderPayment>();
      var n = 0;
      harness.answer(() {
        n++;
        if (n == 1) return Future.value(orderPaymentFixture());
        if (n == 2) {
          return Future.error(const OrderException(code: 'network_error'));
        }
        if (n == 3) return third.future;
        return Future.value(orderPaymentFixture()); // a late "pay now"
      });
      harness.claimAnswer(() => claim.future);
      await pump(tester);
      await tapClaim(tester);

      harness.clock.manualElapsed = const Duration(minutes: 31);
      await tester.pump(const Duration(seconds: 1)); // zero -> ask #2 fails
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 5)); // back-off -> ask #3
      await tester.pump();
      expect(harness.calls, 3);

      claim.complete(claimedFixture());
      await tester.pump();
      await tester.pump();
      third.complete(orderPaymentFixture()); // "pay now" after under review
      await tester.pump();
      await tester.pump();

      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.textContaining(bankSetA.accountNo), findsNothing);
    });
  });
}
