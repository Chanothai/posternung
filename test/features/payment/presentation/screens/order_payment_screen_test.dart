// SCR-08 C1 — every state of the payment page, under the app's real theme
// (`routedApp` installs `AppTheme.dark()`).
//
// Closed-world on purpose (test-quality §4): the page has copy buttons, the
// back button, retry on a failed load, and — only on the payable and overdue
// faces — "ฉันโอนแล้ว". The claim's own behaviour is in
// `order_payment_claim_screen_test.dart`.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/core/error/order_exception.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/core/theme/app_colors.dart';
import 'package:posternung/core/widgets/order_status_badge.dart';
import 'package:posternung/core/widgets/orders_support_notice.dart';
import 'package:posternung/features/payment/domain/entities/order_payment.dart';
import 'package:posternung/features/payment/presentation/screens/order_payment_screen.dart';

import '../../../../support/backend_envelope_fixture.dart';
import '../../../../support/clipboard_probe.dart';
import '../../../../support/payment_fixtures.dart';
import '../../../../support/payment_harness.dart';
import '../../../../support/router_harness.dart';

void main() {
  late PaymentHarness harness;
  setUp(() => harness = PaymentHarness());

  Future<void> pump(WidgetTester tester, {bool settle = false}) async {
    await tester.pumpWidget(
      harness.scope(
        routedApp(
          routes: routesHosting(const OrderPaymentScreen(orderId: 'o1')),
        ),
      ),
    );
    // A pending order owns a `Timer.periodic`, which `pumpAndSettle` would
    // wait on forever — so pump by hand.
    await tester.pump();
    await tester.pump();
    if (settle) await tester.pumpAndSettle();
  }

  final supportNotice = find.byType(OrdersSupportNotice);
  Finder copyButton(String tooltip) => find.byTooltip(tooltip);

  void expectNoAccountOnScreen(WidgetTester tester) {
    for (final secret in [
      bankSetA.accountNo,
      bankSetA.accountName,
      bankSetA.bankName,
      bankSetB.accountNo,
      '111-1-11111-1',
    ]) {
      expect(find.textContaining(secret), findsNothing, reason: secret);
    }
  }

  Future<void> expectLineCopyWorks(WidgetTester tester) async {
    expect(supportNotice, findsOneWidget);
    final probe = ClipboardProbe(tester);
    await tester.tap(copyButton(AppStrings.ordersCopyLineTooltip));
    await tester.pump();
    expect(probe.copied, [AppStrings.supportLineId]);
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('runs under the app theme, not ThemeData() defaults', (
    tester,
  ) async {
    harness.answerWith(orderPaymentFixture());
    await pump(tester);
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor,
      AppColors.surfaceDark,
    );
  });

  group('loading · error', () {
    testWidgets('loading: a spinner, and no account yet', (tester) async {
      final pending = Completer<OrderPayment>();
      harness.answer(() => pending.future);
      await pump(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expectNoAccountOnScreen(tester);
      pending.complete(orderPaymentFixture());
      await tester.pump();
      await tester.pump();
    });

    testWidgets('error: message + retry + LINE; retry asks again and '
        'recovers', (tester) async {
      var fail = true;
      harness.answer(() async {
        if (fail) throw const OrderException(code: 'network_error');
        return orderPaymentFixture();
      });
      await pump(tester);

      expect(find.text(AppStrings.paymentErrorTitle), findsOneWidget);
      expect(find.text(AppStrings.authErrorNetwork), findsOneWidget);
      expect(supportNotice, findsOneWidget);
      expectNoAccountOnScreen(tester);

      fail = false;
      await tester.tap(find.text(AppStrings.ordersErrorRetryCta));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text(bankSetA.accountName), findsOneWidget);
      expect(harness.calls, 2);
    });

    testWidgets('a 500-class failure says so in this app\'s own words', (
      tester,
    ) async {
      harness.answer(
        () async => throw const OrderException(code: 'server_error'),
      );
      await pump(tester);
      expect(find.text(AppStrings.authErrorServer), findsOneWidget);
    });
  });

  testWidgets('404 (not found OR not yours — the same answer): its own face, '
      'a way on, LINE, and no account', (tester) async {
    harness.answer(
      () async => throw const OrderException(code: 'ORDER_NOT_FOUND'),
    );
    await pump(tester);

    expect(find.text(AppStrings.paymentNotFoundTitle), findsOneWidget);
    expect(find.text(AppStrings.paymentNotFoundCta), findsOneWidget);
    expect(find.text(AppStrings.paymentErrorTitle), findsNothing);
    expect(supportNotice, findsOneWidget);
    expectNoAccountOnScreen(tester);
  });

  group('pending (AWAITING_PAYMENT · not overdue · account present)', () {
    testWidgets('AC-11/12 set A: bank, holder, number, PromptPay, amount, '
        'order number — all from the API', (tester) async {
      harness.answerWith(orderPaymentFixture());
      await pump(tester);

      expect(find.text(bankSetA.bankName), findsOneWidget);
      expect(find.text(bankSetA.accountName), findsOneWidget);
      expect(find.text('111-1-11111-1'), findsOneWidget);
      expect(find.text('000-000-0000'), findsOneWidget);
      expect(find.text('฿1,250.00'), findsOneWidget);
      expect(find.text('PN-261225-0001'), findsOneWidget);
    });

    testWidgets('🔴 AC-11/12 mutation (constants in the widget): set B on '
        'the wire shows set B and not one character of set A', (tester) async {
      harness.answerWith(
        orderPaymentFixture(
          bankTransfer: bankSetB,
          totalAmount: '99.50',
          orderNo: 'PN-261225-0042',
        ),
      );
      await pump(tester);

      expect(find.text(bankSetB.bankName), findsOneWidget);
      expect(find.text(bankSetB.accountName), findsOneWidget);
      expect(find.text('222-2-22222-2'), findsOneWidget);
      expect(find.text('฿99.50'), findsOneWidget);
      expect(find.text('PN-261225-0042'), findsOneWidget);
      expectNoAccountOnScreen(tester); // nothing of set A (or raw B digits)
      expect(find.text(bankSetA.accountName), findsNothing);
      expect(find.text(bankSetA.bankName), findsNothing);
      // promptpay_id: null => no PromptPay row, not an empty one.
      expect(find.text(AppStrings.paymentFieldPromptPay), findsNothing);
      expect(
        copyButton(
          '${AppStrings.paymentCopyPrefix}'
          '${AppStrings.paymentFieldPromptPay}',
        ),
        findsNothing,
      );
    });

    testWidgets('🔴 AC-1 mutation (compute the amount in the app): the amount '
        'is the server\'s total_amount, character for character', (
      tester,
    ) async {
      // 2^53 + 1: the first integer a `double` cannot hold — a round trip
      // through `num` (`formatThbPrice`) prints ...992.00, not ...993.00.
      harness.answerWith(
        orderPaymentFixture(totalAmount: '9007199254740993.00'),
      );
      await pump(tester);
      expect(find.text('฿9,007,199,254,740,993.00'), findsOneWidget);
      expect(find.text('฿9,007,199,254,740,992.00'), findsNothing);
    });

    testWidgets('🔴 AC-2 mutation (copy the formatted value): each copy '
        'button puts the API\'s value on the clipboard, not what is drawn', (
      tester,
    ) async {
      harness.answerWith(orderPaymentFixture());
      await pump(tester);
      final probe = ClipboardProbe(tester);

      Future<void> copy(String field) async {
        final button = copyButton('${AppStrings.paymentCopyPrefix}$field');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();
        // The confirmation SnackBar sits over the lower rows; let it go.
        await tester.pump(const Duration(seconds: 5));
        await tester.pump(const Duration(seconds: 1));
      }

      final orderNoButton = copyButton(AppStrings.ordersCopyOrderNoTooltip);
      await tester.ensureVisible(orderNoButton);
      await tester.tap(orderNoButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      await copy(AppStrings.paymentFieldBank);
      await copy(AppStrings.paymentFieldAccountName);
      await copy(AppStrings.paymentFieldAccountNo);
      await copy(AppStrings.paymentFieldPromptPay);
      await copy(AppStrings.paymentFieldAmount);

      expect(probe.copied, [
        'PN-261225-0001',
        bankSetA.bankName,
        bankSetA.accountName,
        '1111111111', // not 111-1-11111-1
        '0000000000', // not 000-000-0000
        '1250.00', // not ฿1,250.00
      ]);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('AC-10: the order number is on screen with the owner\'s '
        'sentence beside it', (tester) async {
      harness.answerWith(orderPaymentFixture());
      await pump(tester);
      expect(find.text('กรุณาใส่เลขนี้ในบันทึกช่วยจำตอนโอน'), findsOneWidget);
    });

    testWidgets('AC-1 (negative): no card form, no method picker, no QR, no '
        'dollar, no upload — and the one button is "ฉันโอนแล้ว" (the rest is '
        'copy and back)', (tester) async {
      harness.answerWith(orderPaymentFixture());
      await pump(tester);

      expect(find.byType(TextField), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.byType(Radio), findsNothing);
      expect(find.byType(Switch), findsNothing);
      // 🔴 exactly one real button: "ฉันโอนแล้ว". No upload, no second CTA.
      expect(find.byType(ElevatedButton), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ElevatedButton),
          matching: find.text(AppStrings.paymentClaimCta),
        ),
        findsOneWidget,
      );
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      for (final word in [
        'QR',
        'บัตร',
        'Visa',
        'Stripe',
        'TrueMoney',
        r'$',
        'สลิป',
        'อัปโหลด',
        'แนบ',
      ]) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }

      // The only pressable things, by name.
      final tooltips = tester
          .widgetList<IconButton>(find.byType(IconButton))
          .map((b) => b.tooltip)
          .toSet();
      expect(tooltips, {
        AppStrings.checkoutBackButtonTooltip,
        AppStrings.ordersCopyOrderNoTooltip,
        '${AppStrings.paymentCopyPrefix}${AppStrings.paymentFieldAmount}',
        '${AppStrings.paymentCopyPrefix}${AppStrings.paymentFieldBank}',
        '${AppStrings.paymentCopyPrefix}${AppStrings.paymentFieldAccountName}',
        '${AppStrings.paymentCopyPrefix}${AppStrings.paymentFieldAccountNo}',
        '${AppStrings.paymentCopyPrefix}${AppStrings.paymentFieldPromptPay}',
      });
    });

    testWidgets('the owner\'s approved sentences for this state are on '
        'screen, verbatim', (tester) async {
      harness.answerWith(orderPaymentFixture());
      await pump(tester);
      expect(
        find.text(
          'โปสเตอร์ใบนี้ถูกกันไว้ให้คุณแล้ว กรุณาชำระเงินภายในเวลาที่กำหนด',
        ),
        findsOneWidget,
      );
      expect(find.text('กรุณาโอนให้ตรงยอดนี้'), findsOneWidget);
    });

    testWidgets('AC-3: the clock shows the server\'s span and ticks on the '
        'stopwatch', (tester) async {
      harness.answerWith(orderPaymentFixture());
      await pump(tester);
      expect(find.text('30:00'), findsOneWidget);
      expect(find.text(AppStrings.paymentCountdownLabel), findsOneWidget);

      harness.clock.manualElapsed = const Duration(minutes: 12, seconds: 30);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('17:30'), findsOneWidget);
    });

    testWidgets('no server clock => no clock row at all (not a made-up one)', (
      tester,
    ) async {
      harness.answerWith(orderPaymentFixture(noServerNow: true));
      await pump(tester);
      expect(find.text(AppStrings.paymentCountdownLabel), findsNothing);
      expect(find.text(bankSetA.accountName), findsOneWidget);
    });

    testWidgets('🔴 AC-5 mutation (decide from the device clock): the server '
        'says NOT overdue, payment_due_at is decades before today — the '
        'page still offers the account', (tester) async {
      harness.answerWith(
        orderPaymentFixture(
          serverReceivedAt: DateTime.utc(2001, 1, 1, 0, 0),
          paymentDueAt: DateTime.utc(2001, 1, 1, 0, 30),
        ),
      );
      await pump(tester);
      expect(find.text(bankSetA.accountName), findsOneWidget);
      expect(find.text(AppStrings.paymentOverdueNotice), findsNothing);
    });

    testWidgets('🔴 AC-3 mutation (drop the reload on resume): coming back '
        'to the app asks the server again and re-anchors on the new answer', (
      tester,
    ) async {
      harness.answerSequence([
        orderPaymentFixture(),
        orderPaymentFixture(
          bankTransfer: bankSetB,
          serverReceivedAt: DateTime.utc(2026, 12, 25, 12, 50),
        ),
      ]);
      await pump(tester);
      expect(harness.calls, 1);
      expect(find.text(bankSetA.accountName), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(harness.calls, 1, reason: 'going away is not a reason to ask');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(harness.calls, 2);
      expect(find.text(bankSetB.accountName), findsOneWidget);
      expect(find.text(bankSetA.accountName), findsNothing);
      expect(find.text('10:00'), findsOneWidget, reason: 're-anchored');
      expect(harness.clocks, hasLength(2));
    });

    testWidgets('🔴 A12-D6 a reload that fails over a payable page: no stale '
        'account is left standing — the "checking" face, retry, LINE', (
      tester,
    ) async {
      var n = 0;
      harness.answer(() async {
        if (++n == 1) return orderPaymentFixture();
        throw const OrderException(code: 'network_error');
      });
      await pump(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expectNoAccountOnScreen(tester);
      expect(find.text('฿1,250.00'), findsNothing, reason: 'no amount either');
      expect(find.text(AppStrings.paymentCountdownLabel), findsNothing);
      expect(find.text(AppStrings.paymentCheckingNotice), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(AppStrings.ordersErrorRetryCta), findsOneWidget);
      expect(supportNotice, findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      // It does not announce a timeout: only the server does that.
      expect(find.text(AppStrings.paymentOverdueNotice), findsNothing);

      // The retry button asks, and a good answer brings the page back.
      await tester.tap(find.text(AppStrings.ordersErrorRetryCta));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(harness.calls, 3);
      expect(find.text(AppStrings.paymentCheckingNotice), findsOneWidget);
    });

    testWidgets('retry on the checking face recovers the payable page', (
      tester,
    ) async {
      var n = 0;
      harness.answer(() async {
        if (n++ == 1) throw const OrderException(code: 'network_error');
        return orderPaymentFixture();
      });
      await pump(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(find.text(AppStrings.paymentCheckingNotice), findsOneWidget);

      await tester.tap(find.text(AppStrings.ordersErrorRetryCta));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(find.text(bankSetA.accountName), findsOneWidget);
      expect(find.text(AppStrings.paymentCheckingNotice), findsNothing);
    });

    testWidgets('🔴 A12-D6 the clock at zero hides the account before the '
        'answer is in, and the page comes back when the server says there '
        'is time', (tester) async {
      final second = Completer<OrderPayment>();
      var n = 0;
      harness.answer(
        () => ++n == 1
            ? Future.value(
                orderPaymentFixture(
                  serverReceivedAt: DateTime.utc(2026, 12, 25, 12, 59, 58),
                ),
              )
            : second.future,
      );
      await pump(tester);
      expect(find.text(bankSetA.accountName), findsOneWidget);

      harness.clock.manualElapsed = const Duration(seconds: 3);
      await tester.pump(const Duration(seconds: 1));
      expectNoAccountOnScreen(tester);
      expect(find.text(AppStrings.paymentCheckingNotice), findsOneWidget);
      expect(find.text('00:00'), findsNothing);

      second.complete(
        orderPaymentFixture(
          serverReceivedAt: DateTime.utc(2026, 12, 25, 12, 55),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text(bankSetA.accountName), findsOneWidget);
      expect(find.text('05:00'), findsOneWidget);
      expect(find.text(AppStrings.paymentCheckingNotice), findsNothing);
    });

    testWidgets('a reload in flight on coming back says it is updating, and '
        'the account stays readable meanwhile', (tester) async {
      final second = Completer<OrderPayment>();
      var n = 0;
      harness.answer(
        () => ++n == 1 ? Future.value(orderPaymentFixture()) : second.future,
      );
      await pump(tester);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text(bankSetA.accountName), findsOneWidget);

      second.complete(orderPaymentFixture());
      await tester.pump();
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('a reload that fails over a NON-payable page keeps it and '
        'says so on the side', (tester) async {
      var n = 0;
      harness.answer(() async {
        if (++n == 1) {
          return orderPaymentFixture(
            status: OrderStatus.paymentReview,
            bankTransfer: null,
          );
        }
        throw const OrderException(code: 'network_error');
      });
      await pump(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text(AppStrings.paymentReviewNotice), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('🔴 a reload that answers 503 replaces the stale account '
        'with the approved sentence', (tester) async {
      var n = 0;
      harness.answer(() async {
        if (++n == 1) return orderPaymentFixture();
        throw OrderException.fromEnvelope(
          backendEnvelopeFixture(
            code: 'PAYMENT_DESTINATION_NOT_CONFIGURED',
            message: 'x',
            statusCode: 503,
          ),
        );
      });
      await pump(tester);
      expect(find.text(bankSetA.accountName), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text(AppStrings.paymentNotConfiguredNotice), findsOneWidget);
      expectNoAccountOnScreen(tester);
      expect(find.text('฿1,250.00'), findsNothing);
      expect(supportNotice, findsOneWidget);
    });

    testWidgets('a reload that answers 404 replaces the stale account '
        'instead of leaving it on screen', (tester) async {
      var n = 0;
      harness.answer(() async {
        if (++n == 1) return orderPaymentFixture();
        throw const OrderException(code: 'ORDER_NOT_FOUND');
      });
      await pump(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text(AppStrings.paymentNotFoundTitle), findsOneWidget);
      expectNoAccountOnScreen(tester);
    });
  });

  group('overdue (the SERVER says so)', () {
    OrderPayment overdue({DateTime? due, DateTime? now}) => orderPaymentFixture(
      isPaymentOverdue: true,
      bankTransfer: null,
      paymentDueAt: due,
      serverReceivedAt: now,
    );

    testWidgets('AC-5/AC-9: the owner\'s sentence, the badge, the order '
        'number, LINE — and no account, no amount, no clock', (tester) async {
      harness.answerWith(overdue());
      await pump(tester);

      expect(
        find.text(
          'หมดเวลาชำระแล้ว กรุณาอย่าโอนเงิน · '
          'หากโอนไปแล้ว กด "ฉันโอนแล้ว" หรือติดต่อ LINE @frameshine',
        ),
        findsOneWidget,
      );
      expect(find.text('หมดเวลาชำระ'), findsOneWidget); // the badge
      expect(find.text('PN-261225-0001'), findsOneWidget);
      expectNoAccountOnScreen(tester);
      expect(find.textContaining('฿'), findsNothing);
      expect(find.text(AppStrings.paymentCountdownLabel), findsNothing);
      await expectLineCopyWorks(tester); // 🔴 mutation: LINE removed
    });

    testWidgets('🔴 AC-5 mutation (decide from the clock): the server says '
        'overdue while payment_due_at is far in the FUTURE — overdue wins', (
      tester,
    ) async {
      harness.answerWith(
        overdue(
          due: DateTime.utc(2099, 1, 1, 1),
          now: DateTime.utc(2099, 1, 1),
        ),
      );
      await pump(tester);
      expect(find.text(AppStrings.paymentOverdueNotice), findsOneWidget);
      expectNoAccountOnScreen(tester);
    });

    testWidgets('does not claim the order was cancelled or released (A7-D3)', (
      tester,
    ) async {
      harness.answerWith(overdue());
      await pump(tester);
      expect(find.textContaining('ยกเลิก'), findsNothing);
      expect(find.textContaining('ปล่อย'), findsNothing);
    });
  });

  group('no account to show', () {
    testWidgets('AC-13: bank_transfer null on a payable order — its own '
        'face, the approved sentence, LINE', (tester) async {
      harness.answerWith(orderPaymentFixture(bankTransfer: null));
      await pump(tester);

      expect(
        find.text('ยังไม่พร้อมรับชำระเงิน กรุณาติดต่อร้าน'),
        findsOneWidget,
      );
      expectNoAccountOnScreen(tester);
      expect(find.textContaining('฿'), findsNothing);
      await expectLineCopyWorks(tester);
    });

    testWidgets('AC-13: 503 PAYMENT_DESTINATION_NOT_CONFIGURED — the same '
        'approved sentence, no spinner, LINE', (tester) async {
      harness.answer(
        () async => throw const OrderException(
          code: 'PAYMENT_DESTINATION_NOT_CONFIGURED',
        ),
      );
      await pump(tester);

      expect(
        find.text('ยังไม่พร้อมรับชำระเงิน กรุณาติดต่อร้าน'),
        findsOneWidget,
      );
      expect(find.text(AppStrings.paymentErrorTitle), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await expectLineCopyWorks(tester);
    });

    testWidgets('🔴 AC-8: a 503 envelope whose `details` carries the account '
        'never puts it on screen', (tester) async {
      harness.answer(
        () async => throw OrderException.fromEnvelope(
          backendEnvelopeFixture(
            code: 'PAYMENT_DESTINATION_NOT_CONFIGURED',
            message: 'ยังไม่พร้อมรับชำระเงิน กรุณาติดต่อร้าน',
            statusCode: 503,
            details: [
              {'field': 'bank_transfer', 'message': bankSetA.accountNo},
              {'field': 'account_name', 'message': bankSetA.accountName},
            ],
          ),
        ),
      );
      await pump(tester);

      expect(
        find.text('ยังไม่พร้อมรับชำระเงิน กรุณาติดต่อร้าน'),
        findsOneWidget,
      );
      expectNoAccountOnScreen(tester);
    });

    testWidgets('🔴 AC-8: a validation failure whose `details` names the '
        'account fields shows this app\'s words, never the details', (
      tester,
    ) async {
      harness.answer(
        () async => throw OrderException.fromEnvelope(
          backendEnvelopeFixture(
            code: 'VALIDATION_ERROR',
            message: 'ข้อมูลไม่ถูกต้อง',
            details: [
              {
                'field': 'path.order_id',
                'message': 'bank_transfer ${bankSetA.accountNo}',
              },
            ],
          ),
        ),
      );
      await pump(tester);

      expect(find.text(AppStrings.paymentErrorTitle), findsOneWidget);
      expectNoAccountOnScreen(tester);
      expect(find.textContaining('bank_transfer'), findsNothing);
    });

    testWidgets('AC-8: a transport failure is shown in this app\'s own words '
        'and carries no account', (tester) async {
      harness.answer(
        () async => throw const OrderException(code: 'network_error'),
      );
      await pump(tester);
      expectNoAccountOnScreen(tester);
    });
  });

  group('review and every other status', () {
    testWidgets('PAYMENT_REVIEW: badge + the approved after-claim sentence + '
        'LINE, no account, nothing to press twice', (tester) async {
      harness.answerWith(
        orderPaymentFixture(
          status: OrderStatus.paymentReview,
          bankTransfer: null,
        ),
      );
      await pump(tester);

      expect(find.text('รอตรวจสอบการชำระเงิน'), findsOneWidget);
      expect(
        find.text(
          'โปสเตอร์ใบนี้ยังถูกกันไว้ให้คุณระหว่างรอตรวจสอบ · '
          'ส่งสลิปให้ร้านได้ทาง LINE @frameshine',
        ),
        findsOneWidget,
      );
      expectNoAccountOnScreen(tester);
      expect(find.byType(ElevatedButton), findsNothing);
      await expectLineCopyWorks(tester);
    });

    final labels = <OrderStatus, String>{
      OrderStatus.awaitingShipment: 'ยืนยันการชำระเงินแล้ว รอจัดส่ง',
      OrderStatus.shipped: 'จัดส่งแล้ว',
      OrderStatus.completed: 'คำสั่งซื้อสำเร็จ',
      OrderStatus.cancelled: 'ยกเลิกแล้ว',
      OrderStatus.refunded: 'คืนเงินแล้ว',
      OrderStatus.disputed: 'อยู่ระหว่างตรวจสอบปัญหา',
    };
    for (final entry in labels.entries) {
      testWidgets('${entry.key}: the A7-D7/A8-D1 badge "${entry.value}", '
          'LINE, order number, and no way to pay', (tester) async {
        harness.answerWith(
          orderPaymentFixture(status: entry.key, bankTransfer: null),
        );
        await pump(tester);

        expect(find.text(entry.value), findsOneWidget);
        expect(find.text('PN-261225-0001'), findsOneWidget);
        expectNoAccountOnScreen(tester);
        expect(find.textContaining('฿'), findsNothing);
        expect(find.text(AppStrings.paymentCountdownLabel), findsNothing);
        expect(find.byType(ElevatedButton), findsNothing);
        await expectLineCopyWorks(tester);
      });
    }

    testWidgets('a status this build does not know: the neutral badge and '
        'LINE, no crash', (tester) async {
      harness.answerWith(orderPaymentFixture(status: null, bankTransfer: null));
      await pump(tester);

      expect(find.text('สถานะอื่น ๆ'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLineCopyWorks(tester);
    });

    testWidgets('a stray overdue flag on a non-payable status repaints '
        'nothing (same rule as the order list)', (tester) async {
      harness.answerWith(
        orderPaymentFixture(
          status: OrderStatus.shipped,
          isPaymentOverdue: true,
          bankTransfer: null,
        ),
      );
      await pump(tester);
      expect(find.text('จัดส่งแล้ว'), findsOneWidget);
      expect(find.text(AppStrings.paymentOverdueNotice), findsNothing);
    });

    testWidgets('the badge widget is the shared one (A7-D7 wording lives in '
        'one place)', (tester) async {
      harness.answerWith(
        orderPaymentFixture(status: OrderStatus.shipped, bankTransfer: null),
      );
      await pump(tester);
      expect(find.byType(OrderStatusBadge), findsOneWidget);
    });
  });

  testWidgets('the page never promises that the shop will get in touch '
      '(AC-9 wording rule): no state says ทางร้านจะติดต่อ', (tester) async {
    for (final payment in [
      orderPaymentFixture(isPaymentOverdue: true, bankTransfer: null),
      orderPaymentFixture(bankTransfer: null),
      orderPaymentFixture(
        status: OrderStatus.paymentReview,
        bankTransfer: null,
      ),
      orderPaymentFixture(status: OrderStatus.cancelled, bankTransfer: null),
    ]) {
      harness.answerWith(payment);
      await pump(tester);
      expect(find.textContaining('จะติดต่อ'), findsNothing);
      expect(find.textContaining('ติดต่อกลับ'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the back button is there with its tooltip', (tester) async {
    harness.answerWith(
      orderPaymentFixture(isPaymentOverdue: true, bankTransfer: null),
    );
    await pump(tester);
    expect(
      find.byTooltip(AppStrings.checkoutBackButtonTooltip),
      findsOneWidget,
    );
    expect(find.text(AppStrings.paymentTitle), findsOneWidget);
  });

  group('320 px wide at 2.0x text: nothing overflows, nothing is lost', () {
    Future<void> small(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
    }

    testWidgets('pending', (tester) async {
      await small(tester);
      harness.answerWith(orderPaymentFixture());
      await pump(tester);
      expect(tester.takeException(), isNull);
      expect(find.text(bankSetA.accountName), findsOneWidget);
    });

    testWidgets('overdue', (tester) async {
      await small(tester);
      harness.answerWith(
        orderPaymentFixture(isPaymentOverdue: true, bankTransfer: null),
      );
      await pump(tester);
      expect(tester.takeException(), isNull);
      expect(find.text(AppStrings.paymentOverdueNotice), findsOneWidget);
    });

    testWidgets('checking', (tester) async {
      await small(tester);
      var n = 0;
      harness.answer(() async {
        if (++n == 1) return orderPaymentFixture();
        throw const OrderException(code: 'network_error');
      });
      await pump(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text(AppStrings.paymentCheckingNotice), findsOneWidget);
      expect(find.text(AppStrings.ordersErrorRetryCta), findsOneWidget);
    });
  });
}
