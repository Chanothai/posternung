import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/features/orders/domain/entities/order_payment_status.dart';
import 'package:posternung/features/orders/domain/entities/order_summary.dart';
import 'package:posternung/features/orders/presentation/widgets/order_card.dart';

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
    final cases = <String, (OrderSummary, String)>{
      'awaiting payment': (
        orderSummaryFixture(),
        AppStrings.ordersStatusAwaitingPayment,
      ),
      'payment overdue': (
        orderSummaryFixture(isPaymentOverdue: true),
        AppStrings.ordersStatusPaymentOverdue,
      ),
      'payment review': (
        orderSummaryFixture(status: OrderStatus.paymentReview),
        AppStrings.ordersStatusPaymentReview,
      ),
      'awaiting shipment': (
        orderSummaryFixture(status: OrderStatus.awaitingShipment),
        AppStrings.ordersStatusAwaitingShipment,
      ),
      'payment rejected': (
        orderSummaryFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
        ),
        AppStrings.ordersStatusPaymentRejected,
      ),
      'shipped': (
        orderSummaryFixture(status: OrderStatus.shipped),
        AppStrings.ordersStatusShipped,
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
      });
    });

    test('the seven labels are distinct strings', () {
      final labels = {
        ...cases.values.map((v) => v.$2),
        AppStrings.ordersStatusOther,
      };
      expect(labels.length, 7);
    });
  });

  group('AC-1 content', () {
    testWidgets('order number, title, date and total from the decimal string', (
      tester,
    ) async {
      await _pump(
        tester,
        orderSummaryFixture(
          totalAmount: '12500.5',
          createdAt: DateTime(2026, 3, 7, 9),
        ),
      );
      expect(find.text('PN-261216-0001'), findsOneWidget);
      expect(find.text('Blade Runner'), findsOneWidget);
      expect(find.text('07/03/2026'), findsOneWidget);
      expect(find.text('฿12,500.50'), findsOneWidget);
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
        'คำสั่งซื้อนี้ยังไม่ถูกยกเลิกในระบบ '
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
