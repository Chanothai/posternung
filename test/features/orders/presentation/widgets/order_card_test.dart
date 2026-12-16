import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/core/utils/currency_formatter.dart';
import 'package:posternung/features/orders/domain/entities/order_payment_status.dart';
import 'package:posternung/features/orders/domain/entities/order_summary.dart';
import 'package:posternung/features/orders/presentation/widgets/copy_icon_button.dart';
import 'package:posternung/features/orders/presentation/widgets/order_card.dart';
import 'package:posternung/features/orders/presentation/widgets/orders_support_notice.dart';

import '../../../../support/clipboard_probe.dart';
import '../../../../support/orders_fixtures.dart';
import '../../../../support/router_harness.dart';

Widget _wrap(OrderSummary order) => routedApp(
  routes: routesHosting(
    Scaffold(
      body: SingleChildScrollView(child: OrderCard(order: order)),
    ),
  ),
);

Future<void> _pump(WidgetTester tester, OrderSummary order) async {
  await tester.pumpWidget(_wrap(order));
  await tester.pumpAndSettle();
}

Set<String> _tooltips(WidgetTester tester) => tester
    .widgetList<IconButton>(find.byType(IconButton))
    .map((b) => b.tooltip!)
    .toSet();

void main() {
  group('the six badges + the neutral one (A7-D7 wording)', () {
    // 🔴 Literals copied character for character from ADR-0035 Amendment 7
    // A7-D7 — NOT `AppStrings.*`: comparing the constant with itself would
    // stay green when the wording drifts. D1 removed the slip from the app,
    // so the words say "การชำระเงิน", never "สลิป".
    final cases = <String, (OrderSummary, String)>{
      'awaiting payment': (orderSummaryFixture(), 'รอชำระเงิน'),
      'payment overdue': (
        orderSummaryFixture(isPaymentOverdue: true),
        'หมดเวลาชำระ',
      ),
      'payment review': (
        orderSummaryFixture(status: OrderStatus.paymentReview),
        'รอตรวจสอบการชำระเงิน',
      ),
      'awaiting shipment': (
        orderSummaryFixture(status: OrderStatus.awaitingShipment),
        'ยืนยันการชำระเงินแล้ว รอจัดส่ง',
      ),
      'payment rejected': (
        orderSummaryFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
          cancellationReason: 'ยอดโอนไม่ตรงกับคำสั่งซื้อ',
        ),
        'การชำระเงินถูกปฏิเสธ',
      ),
      'shipped': (
        orderSummaryFixture(
          status: OrderStatus.shipped,
          carrier: 'Kerry',
          trackingNo: 'KE123456',
        ),
        'จัดส่งแล้ว',
      ),
    };

    cases.forEach((name, c) {
      testWidgets(name, (tester) async {
        await _pump(tester, c.$1);
        expect(find.text(c.$2), findsOneWidget);
        // exactly one badge: none of the other labels is on the card.
        for (final other in cases.values.map((v) => v.$2)) {
          if (other != c.$2) expect(find.text(other), findsNothing);
        }
        // No card, in any state, talks about a slip (A7-D7).
        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? '')
            .join('\n');
        expect(texts, isNot(contains('สลิป')));
      });
    });

    test('the app strings are exactly those literals', () {
      expect(AppStrings.ordersStatusAwaitingPayment, 'รอชำระเงิน');
      expect(AppStrings.ordersStatusPaymentOverdue, 'หมดเวลาชำระ');
      expect(AppStrings.ordersStatusPaymentReview, 'รอตรวจสอบการชำระเงิน');
      expect(
        AppStrings.ordersStatusAwaitingShipment,
        'ยืนยันการชำระเงินแล้ว รอจัดส่ง',
      );
      expect(AppStrings.ordersStatusPaymentRejected, 'การชำระเงินถูกปฏิเสธ');
      expect(AppStrings.ordersStatusShipped, 'จัดส่งแล้ว');
    });

    test('the seven labels are distinct strings', () {
      final labels = {
        ...cases.values.map((v) => v.$2),
        AppStrings.ordersStatusOther,
      };
      expect(labels.length, 7);
    });
  });

  group('A7-D3 — overdue is the server\'s flag, never the device clock', () {
    // The two inputs contradict each other, with dates 25 years either side
    // of any run time: whatever the clock says, the answer must follow the
    // flag. (Fixtures used to pin `paymentDueAt: null`, which made a
    // clock-comparing card indistinguishable from a correct one.)
    testWidgets('due date long past but the flag is false -> still '
        '"รอชำระเงิน", not overdue', (tester) async {
      await _pump(
        tester,
        orderSummaryFixture(paymentDueAt: farPast, isPaymentOverdue: false),
      );
      expect(find.text(AppStrings.ordersStatusAwaitingPayment), findsOneWidget);
      expect(find.text(AppStrings.ordersStatusPaymentOverdue), findsNothing);
      expect(find.text(AppStrings.ordersOverdueNote), findsNothing);
    });

    testWidgets('due date far in the future but the flag is true -> '
        '"หมดเวลาชำระ"', (tester) async {
      await _pump(
        tester,
        orderSummaryFixture(paymentDueAt: farFuture, isPaymentOverdue: true),
      );
      expect(find.text(AppStrings.ordersStatusPaymentOverdue), findsOneWidget);
      expect(find.text(AppStrings.ordersStatusAwaitingPayment), findsNothing);
      expect(find.text(AppStrings.ordersOverdueNote), findsOneWidget);
    });
  });

  group('AC-1 content', () {
    testWidgets('order number, title and the total — formatted from the '
        'decimal string, not through a double', (tester) async {
      // 2^53 + 1: a double rounds it to ...992, so the double-based
      // `formatThbPrice` and the string-based `formatThbDecimal` disagree.
      const amount = '9007199254740993.10';
      expect(
        formatThbPrice(amount),
        isNot(formatThbDecimal(amount)),
        reason: 'the amount must tell the two formatters apart',
      );
      await _pump(tester, orderSummaryFixture(totalAmount: amount));
      expect(find.text('PN-261216-0001'), findsOneWidget);
      expect(find.text('Blade Runner'), findsOneWidget);
      expect(find.text('฿9,007,199,254,740,993.10'), findsOneWidget);
      expect(find.text(formatThbPrice(amount)), findsNothing);
    });

    testWidgets('a small total keeps two decimals', (tester) async {
      await _pump(tester, orderSummaryFixture(totalAmount: '12500.5'));
      expect(find.text('฿12,500.50'), findsOneWidget);
    });

    testWidgets('the date is the buyer\'s local calendar day, not the UTC '
        'day of the instant', (tester) async {
      // 20:00Z on 6 March is already 7 March in +07 (Thailand).
      final instant = DateTime.utc(2026, 3, 6, 20);
      String two(int n) => n.toString().padLeft(2, '0');
      final local = instant.toLocal();
      final expected = '${two(local.day)}/${two(local.month)}/${local.year}';

      await _pump(tester, orderSummaryFixture(createdAt: instant));

      expect(find.text(expected), findsOneWidget);
      if (instant.toLocal().day != instant.day) {
        // Only on a machine whose zone differs from UTC across this
        // instant does the assertion above tell local from UTC. In +07:
        expect(find.text('06/03/2026'), findsNothing);
      }
      if (instant.timeZoneOffset == const Duration(hours: 7)) {
        expect(find.text('07/03/2026'), findsOneWidget);
      }
    });

    testWidgets('thumbnail null -> placeholder, no crash', (tester) async {
      await _pump(tester, orderSummaryFixture(itemThumbnailUrl: null));
      expect(find.byKey(orderThumbnailPlaceholderKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('thumbnail that fails to load -> placeholder, no crash', (
      tester,
    ) async {
      // flutter_test's HTTP client answers every request with 400, so the
      // image errors out — the stale-URL case.
      await _pump(
        tester,
        orderSummaryFixture(itemThumbnailUrl: 'https://cdn.example/gone.jpg'),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(orderThumbnailPlaceholderKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('per-status notes', () {
    testWidgets('overdue: the A7-D7 sentence, and it never claims a '
        'cancellation or a release', (tester) async {
      await _pump(tester, orderSummaryFixture(isPaymentOverdue: true));

      expect(find.text(AppStrings.ordersOverdueNote), findsOneWidget);
      expect(
        AppStrings.ordersOverdueNote,
        // A7-D7, character for character.
        'คำสั่งซื้อยังไม่ถูกยกเลิกในระบบ '
        'หากโอนเงินแล้วโปรดติดต่อ LINE @frameshine',
      );
      // Closed-world over every string on the card: nothing says cancelled
      // or released.
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .join('\n');
      expect(texts, isNot(contains('ยกเลิกแล้ว')));
      expect(texts, isNot(contains('ถูกยกเลิก ')));
      expect(texts, isNot(contains('ปล่อย')));
      expect(texts, isNot(contains('คืนสต็อก')));
    });

    testWidgets('rejected: shows "เหตุผล: <reason>" verbatim', (tester) async {
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
          cancellationReason: 'ยอดโอนไม่ตรงกับคำสั่งซื้อ',
        ),
      );
      expect(find.text('เหตุผล: ยอดโอนไม่ตรงกับคำสั่งซื้อ'), findsOneWidget);
    });

    testWidgets('rejected with a null reason: badge only, no "เหตุผล"', (
      tester,
    ) async {
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
        ),
      );
      expect(find.text(AppStrings.ordersStatusPaymentRejected), findsOneWidget);
      expect(find.textContaining('เหตุผล'), findsNothing);
    });

    testWidgets('🔴 CANCELLED that is not a rejected payment never says '
        'rejected — even with a reason on the row', (tester) async {
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.verified,
          cancellationReason: 'ผู้ขายยกเลิก',
        ),
      );
      expect(find.text(AppStrings.ordersStatusPaymentRejected), findsNothing);
      expect(find.textContaining('ปฏิเสธ'), findsNothing);
      expect(find.textContaining('เหตุผล'), findsNothing);
      expect(find.text(AppStrings.ordersStatusOther), findsOneWidget);
    });

    testWidgets('shipped: carrier, tracking number, copy button, 7-day '
        'notice', (tester) async {
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.shipped,
          carrier: 'Kerry',
          trackingNo: 'KE123456',
        ),
      );
      expect(find.text('ขนส่ง: Kerry'), findsOneWidget);
      expect(find.text('เลขพัสดุ: KE123456'), findsOneWidget);
      expect(find.text(AppStrings.ordersShippedProblemNote), findsOneWidget);
      expect(
        AppStrings.ordersShippedProblemNote,
        'พบปัญหาเกี่ยวกับสินค้า ติดต่อ LINE @frameshine ภายใน 7 วันหลังจัดส่ง',
      );
      expect(
        find.byTooltip(AppStrings.ordersCopyTrackingTooltip),
        findsOneWidget,
      );
    });

    testWidgets('shipped with no carrier and no tracking: no crash, no '
        'copy-tracking button, the 7-day notice stays', (tester) async {
      await _pump(tester, orderSummaryFixture(status: OrderStatus.shipped));
      expect(
        find.byTooltip(AppStrings.ordersCopyTrackingTooltip),
        findsNothing,
      );
      expect(find.textContaining('เลขพัสดุ'), findsNothing);
      expect(find.text(AppStrings.ordersShippedProblemNote), findsOneWidget);
    });
  });

  group('DISPUTED / REFUNDED / unknown — neutral, no way in', () {
    for (final status in <OrderStatus?>[
      OrderStatus.disputed,
      OrderStatus.refunded,
      OrderStatus.completed,
      null,
    ]) {
      testWidgets('$status: neutral badge, only the order-number copy button', (
        tester,
      ) async {
        await _pump(tester, orderSummaryFixture(status: status));
        expect(tester.takeException(), isNull);
        expect(find.text(AppStrings.ordersStatusOther), findsOneWidget);
        expect(_tooltips(tester), {AppStrings.ordersCopyOrderNoTooltip});
        expect(find.byType(ElevatedButton), findsNothing);
        expect(find.byType(FilledButton), findsNothing);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.byType(TextButton), findsNothing);
      });
    }
  });

  group('closed world of what can be pressed on a card', () {
    final allStates = <OrderSummary>[
      orderSummaryFixture(),
      orderSummaryFixture(isPaymentOverdue: true),
      orderSummaryFixture(status: OrderStatus.paymentReview),
      orderSummaryFixture(status: OrderStatus.awaitingShipment),
      orderSummaryFixture(
        status: OrderStatus.cancelled,
        paymentStatus: OrderPaymentStatus.rejected,
        cancellationReason: 'x',
      ),
      orderSummaryFixture(
        status: OrderStatus.shipped,
        carrier: 'Kerry',
        trackingNo: 'KE1',
      ),
      orderSummaryFixture(status: OrderStatus.disputed),
    ];

    testWidgets('only copy buttons — no "report a problem", no "received" — '
        'in any state', (tester) async {
      for (final order in allStates) {
        await _pump(tester, order);
        final allowed = {
          AppStrings.ordersCopyOrderNoTooltip,
          AppStrings.ordersCopyTrackingTooltip,
        };
        expect(_tooltips(tester).difference(allowed), isEmpty);
        expect(find.byType(ElevatedButton), findsNothing);
        expect(find.byType(FilledButton), findsNothing);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.byType(TextButton), findsNothing);
        // Every tap target is one of those IconButtons (each renders one
        // InkWell) — the card itself is not tappable.
        expect(
          find.byType(InkWell).evaluate().length,
          find.byType(IconButton).evaluate().length,
        );
        expect(find.textContaining('แจ้งปัญหา'), findsNothing);
        expect(find.textContaining('ได้รับสินค้า'), findsNothing);
        expect(find.textContaining('ยืนยันการรับ'), findsNothing);
      }
    });
  });

  group('tap targets (A11y)', () {
    testWidgets('every copy button on a card with all three meets the '
        'Android 48dp and iOS 44pt guidelines', (tester) async {
      final handle = tester.ensureSemantics();
      // Order-number copy + tracking copy on the card…
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.shipped,
          carrier: 'Kerry',
          trackingNo: 'KE123456',
        ),
      );
      expect(find.byType(CopyIconButton), findsNWidgets(2));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('the support notice\'s LINE copy button too', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        routedApp(
          routes: routesHosting(const Scaffold(body: OrdersSupportNotice())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CopyIconButton), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      handle.dispose();
    });
  });

  group('copy puts the right value on the clipboard', () {
    testWidgets('order number — not the row id', (tester) async {
      final probe = ClipboardProbe(tester);
      await _pump(tester, orderSummaryFixture());

      await tester.tap(find.byTooltip(AppStrings.ordersCopyOrderNoTooltip));
      await tester.pump();

      expect(probe.copied, ['PN-261216-0001']);
      expect(find.text(AppStrings.ordersCopyOrderNoDone), findsOneWidget);
    });

    testWidgets('tracking number — not the carrier, not the order number', (
      tester,
    ) async {
      final probe = ClipboardProbe(tester);
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.shipped,
          carrier: 'Kerry',
          trackingNo: 'KE123456',
        ),
      );

      await tester.tap(find.byTooltip(AppStrings.ordersCopyTrackingTooltip));
      await tester.pump();

      expect(probe.copied, ['KE123456']);
      expect(find.text(AppStrings.ordersCopyTrackingDone), findsOneWidget);
    });
  });
}
