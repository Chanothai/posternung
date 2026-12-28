import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posternung/core/router/app_routes.dart';
import 'package:posternung/core/theme/app_colors.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/core/design_system/app_spacing.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/core/utils/currency_formatter.dart';
import 'package:posternung/core/catalog/order_display_status.dart';
import 'package:posternung/core/catalog/order_payment_status.dart';
import 'package:posternung/features/orders/domain/entities/order_summary.dart';
import 'package:posternung/core/widgets/copy_icon_button.dart';
import 'package:posternung/features/orders/presentation/widgets/order_card.dart';
import 'package:posternung/core/widgets/order_status_badge.dart';
import 'package:posternung/core/widgets/orders_support_notice.dart';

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
  group('the eleven badges (A7-D7 + A8-D1 wording)', () {
    // 🔴 Literals copied character for character from ADR-0035 Amendment 7
    // A7-D7 and Amendment 8 A8-D1 — NOT `AppStrings.*`: comparing the
    // constant with itself would stay green when the wording drifts. D1
    // removed the slip from the app, so the words say "การชำระเงิน", never
    // "สลิป".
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
      'completed': (
        orderSummaryFixture(status: OrderStatus.completed),
        'คำสั่งซื้อสำเร็จ',
      ),
      'cancelled (not a rejected payment)': (
        orderSummaryFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.verified,
        ),
        'ยกเลิกแล้ว',
      ),
      'refunded': (
        orderSummaryFixture(status: OrderStatus.refunded),
        'คืนเงินแล้ว',
      ),
      'refunded whose payment reads REJECTED': (
        orderSummaryFixture(
          status: OrderStatus.refunded,
          paymentStatus: OrderPaymentStatus.rejected,
        ),
        'คืนเงินแล้ว',
      ),
      'disputed': (
        orderSummaryFixture(status: OrderStatus.disputed),
        'อยู่ระหว่างตรวจสอบปัญหา',
      ),
      'unknown status': (orderSummaryFixture(status: null), 'สถานะอื่น ๆ'),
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
      expect(AppStrings.ordersStatusCompleted, 'คำสั่งซื้อสำเร็จ');
      expect(AppStrings.ordersStatusCancelled, 'ยกเลิกแล้ว');
      expect(AppStrings.ordersStatusRefunded, 'คืนเงินแล้ว');
      expect(AppStrings.ordersStatusDisputed, 'อยู่ระหว่างตรวจสอบปัญหา');
      expect(AppStrings.ordersStatusOther, 'สถานะอื่น ๆ');
    });

    test('the eleven labels are distinct strings, one per display status', () {
      final labels = OrderDisplayStatus.values
          .map(OrderStatusBadge.labelOf)
          .toSet();
      expect(OrderDisplayStatus.values.length, 11);
      expect(labels.length, 11);
    });

    test('the disputed label never says "report a problem" (it is not a '
        'button, and OD-2 keeps that path out)', () {
      expect(AppStrings.ordersStatusDisputed, isNot(contains('แจ้งปัญหา')));
    });
  });

  group(
    'narrow surface — no RenderFlex overflow (AC-8 · project-gotchas §5)',
    () {
      // Worst-case card: longest order number shape, a two-digit day, tracking
      // + carrier + ship date. The widths are phone widths (the default
      // 800x600 test surface hides this whole class of bug).
      final worst = orderSummaryFixture(
        orderNo: 'PN-261231-0123',
        createdAt: DateTime(2026, 12, 28),
        status: OrderStatus.disputed,
        carrier: 'Kerry Express',
        trackingNo: 'KEX1234567890123',
        shippedAt: DateTime(2026, 12, 28),
      );
      final due = orderSummaryFixture(
        orderNo: 'PN-261231-0123',
        createdAt: DateTime(2026, 12, 28),
        paymentDueAt: DateTime(2026, 12, 28, 23, 59),
      );
      // The longest note on any card.
      final overdue = orderSummaryFixture(
        orderNo: 'PN-261231-0123',
        createdAt: DateTime(2026, 12, 28),
        isPaymentOverdue: true,
      );

      for (final width in [320.0, 375.0, 402.0]) {
        for (final scale in [1.0, 1.5, 2.0]) {
          testWidgets('width $width x text scale $scale: no exception, copy '
              'button and date both still on the card', (tester) async {
            tester.view.physicalSize = Size(width, 2400);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(
              routedApp(
                routes: routesHosting(
                  Scaffold(
                    body: Builder(
                      builder: (context) => MediaQuery(
                        data: MediaQuery.of(
                          context,
                        ).copyWith(textScaler: TextScaler.linear(scale)),
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                OrderCard(order: worst),
                                OrderCard(order: due),
                                OrderCard(order: overdue),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            // the buyer can still copy the number, and the date is not gone
            expect(
              find.byTooltip(AppStrings.ordersCopyOrderNoTooltip),
              findsNWidgets(3),
            );
            expect(find.text('28 ธ.ค. 2569'), findsNWidgets(3));
            expect(find.text(AppStrings.ordersOverdueNote), findsOneWidget);
          });
        }
      }
    },
  );

  group('A8-D6 header — the date is flush with the card\'s right edge', () {
    // 800 wide at scale 1.0: order number, copy button and date all fit on
    // one line, so "date on the right" must mean the right *edge*, not just
    // "somewhere right of the order number". (402 wraps under the test
    // font's wide glyphs — that width is read on the simulator.)
    for (final width in [800.0, 600.0]) {
      testWidgets('width $width: date right edge == card content right edge', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await _pump(tester, orderSummaryFixture());

        final card = tester.getRect(find.byType(OrderCard));
        final date = tester.getRect(find.text('16 ธ.ค. 2569'));
        final copy = tester.getRect(
          find.byTooltip(AppStrings.ordersCopyOrderNoTooltip),
        );
        // card border (1) + AppSpacing.md padding
        final contentRight = card.right - 1 - AppSpacing.md;
        expect(date.right, closeTo(contentRight, 1));
        // …and it is a real gap, not "touching the copy button"
        expect(date.left - copy.right, greaterThan(AppSpacing.md));
      });
    }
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

    testWidgets('the order date is `d ม.ค. พ.ศ.`, no time, on the buyer\'s '
        'local calendar day', (tester) async {
      // Local constructor: the same wall-clock date in every zone.
      await _pump(
        tester,
        orderSummaryFixture(createdAt: DateTime(2026, 12, 17, 16, 11)),
      );
      expect(find.text('17 ธ.ค. 2569'), findsOneWidget);
      expect(find.text('17 ธ.ค. 2569 16:11'), findsNothing);
      // The old Gregorian `dd/MM/yyyy` is gone from every string on the card.
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .join('\n');
      expect(texts, isNot(contains('/2026')));
    });

    testWidgets('an instant late on the UTC day shows the local day '
        '(7 March in +07, not 6)', (tester) async {
      final instant = DateTime.utc(2026, 3, 6, 20);
      await _pump(tester, orderSummaryFixture(createdAt: instant));
      if (instant.toLocal().timeZoneOffset == const Duration(hours: 7)) {
        expect(find.text('7 มี.ค. 2569'), findsOneWidget);
        expect(find.text('6 มี.ค. 2569'), findsNothing);
      } else {
        expect(find.textContaining('มี.ค. 2569'), findsOneWidget);
      }
    });

    testWidgets('A8-D6 layout: header row (order number + copy, date) sits '
        'above a divider, the thumbnail below it', (tester) async {
      await _pump(tester, orderSummaryFixture());
      final orderNo = tester.getRect(find.text('PN-261216-0001'));
      final date = tester.getRect(find.text('16 ธ.ค. 2569'));
      final divider = tester.getRect(find.byType(Divider));
      final thumb = tester.getRect(find.byKey(orderThumbnailPlaceholderKey));
      // order number left, date right, same header row
      expect(orderNo.left, lessThan(date.left));
      expect((orderNo.center.dy - date.center.dy).abs(), lessThan(12));
      // divider under the header, picture under the divider
      expect(divider.top, greaterThan(orderNo.bottom - 1));
      expect(thumb.top, greaterThan(divider.bottom - 1));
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
    testWidgets('overdue: the A13-D5 sentence, and it never claims a '
        'cancellation or a release', (tester) async {
      await _pump(tester, orderSummaryFixture(isPaymentOverdue: true));

      expect(find.text(AppStrings.ordersOverdueNote), findsOneWidget);
      expect(
        AppStrings.ordersOverdueNote,
        // A13-D5, character for character.
        'เลยกำหนดชำระแล้ว คำสั่งซื้อจะถูกยกเลิกอัตโนมัติ '
        'หากโอนเงินแล้ว กรุณากด "ฉันโอนแล้ว" โดยเร็ว '
        'หรือติดต่อ LINE @frameshine',
      );
      // The note names a button on the payment page — same words, or the buyer
      // looks for one that doesn't exist.
      expect(
        AppStrings.ordersOverdueNote,
        contains('"${AppStrings.paymentClaimCta}"'),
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

    testWidgets('🔴 L-3: the reason is drawn exactly as sent — the same '
        'string the payment page draws, spaces and all — and blank is '
        'hidden', (tester) async {
      const reason = '  โอนใหม่อีกครั้ง  ';
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
          cancellationReason: reason,
        ),
      );
      expect(find.text('เหตุผล: $reason'), findsOneWidget);

      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.cancelled,
          paymentStatus: OrderPaymentStatus.rejected,
          cancellationReason: '   ',
        ),
      );
      expect(find.textContaining('เหตุผล'), findsNothing);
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
      expect(find.text('ยกเลิกแล้ว'), findsOneWidget);
    });

    testWidgets('cancelled by the server for non-payment (no payment row, a '
        'reason on the row): the neutral badge, no reason (A13-D3)', (
      tester,
    ) async {
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.cancelled,
          cancellationReason: 'คำสั่งซื้อถูกยกเลิกเพราะเลยกำหนดชำระเงินแล้ว',
        ),
      );
      expect(find.text('ยกเลิกแล้ว'), findsOneWidget);
      expect(find.textContaining('เลยกำหนดชำระ'), findsNothing);
      expect(find.textContaining('เหตุผล'), findsNothing);
      expect(find.text(AppStrings.ordersOverdueNote), findsNothing);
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
        'พบปัญหาเกี่ยวกับสินค้า ติดต่อ LINE @frameshine ภายใน 7 วันหลังได้รับสินค้า',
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

  group('A8-D2/D3 — closed states, dates and due line', () {
    final shipped = DateTime(2026, 12, 14, 9);

    testWidgets('🔴 COMPLETED shows carrier, tracking + copy, ship date and '
        'the 7-day notice, like SHIPPED', (tester) async {
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.completed,
          carrier: 'Kerry',
          trackingNo: 'KE123456',
          shippedAt: shipped,
        ),
      );
      expect(find.text('ขนส่ง: Kerry'), findsOneWidget);
      expect(find.text('เลขพัสดุ: KE123456'), findsOneWidget);
      expect(find.text('จัดส่งเมื่อ 14 ธ.ค. 2569'), findsOneWidget);
      expect(
        find.text(
          'พบปัญหาเกี่ยวกับสินค้า ติดต่อ LINE @frameshine ภายใน 7 วันหลังได้รับสินค้า',
        ),
        findsOneWidget,
      );
      expect(
        find.byTooltip(AppStrings.ordersCopyTrackingTooltip),
        findsOneWidget,
      );
    });

    testWidgets('SHIPPED shows the ship date as a line without a time', (
      tester,
    ) async {
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.shipped,
          trackingNo: 'KE1',
          shippedAt: DateTime(2026, 12, 14, 9, 30),
        ),
      );
      expect(find.text('จัดส่งเมื่อ 14 ธ.ค. 2569'), findsOneWidget);
      expect(find.textContaining('09:30'), findsNothing);
    });

    testWidgets('DISPUTED shows tracking + ship date and NO 7-day notice', (
      tester,
    ) async {
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.disputed,
          carrier: 'Kerry',
          trackingNo: 'KE777',
          shippedAt: shipped,
        ),
      );
      expect(find.text('เลขพัสดุ: KE777'), findsOneWidget);
      expect(find.text('จัดส่งเมื่อ 14 ธ.ค. 2569'), findsOneWidget);
      expect(find.text(AppStrings.ordersShippedProblemNote), findsNothing);
      expect(find.textContaining('7 วัน'), findsNothing);
    });

    testWidgets('no shipped_at -> no "จัดส่งเมื่อ" line, in any state', (
      tester,
    ) async {
      for (final status in OrderStatus.values) {
        await _pump(tester, orderSummaryFixture(status: status));
        expect(
          find.textContaining('จัดส่งเมื่อ'),
          findsNothing,
          reason: '$status',
        );
      }
    });

    for (final status in <OrderStatus>[
      OrderStatus.cancelled,
      OrderStatus.refunded,
    ]) {
      testWidgets('🔴 $status that is not a rejected payment never shows '
          'cancellation_reason', (tester) async {
        await _pump(
          tester,
          orderSummaryFixture(
            status: status,
            paymentStatus: OrderPaymentStatus.verified,
            cancellationReason: 'เหตุผลภายในของระบบ',
          ),
        );
        expect(find.textContaining('เหตุผล'), findsNothing);
        expect(find.textContaining('ภายในของระบบ'), findsNothing);
      });
    }

    testWidgets('🔴 REFUNDED + payment REJECTED says refunded, not rejected, '
        'and hides the reason', (tester) async {
      await _pump(
        tester,
        orderSummaryFixture(
          status: OrderStatus.refunded,
          paymentStatus: OrderPaymentStatus.rejected,
          cancellationReason: 'ยอดไม่ตรง',
        ),
      );
      expect(find.text('คืนเงินแล้ว'), findsOneWidget);
      expect(find.textContaining('ปฏิเสธ'), findsNothing);
      expect(find.textContaining('เหตุผล'), findsNothing);
    });

    testWidgets('awaiting payment: "โปรดชำระภายใน <date time 24h>"', (
      tester,
    ) async {
      await _pump(
        tester,
        orderSummaryFixture(paymentDueAt: DateTime(2026, 12, 17, 16, 11)),
      );
      expect(find.text('โปรดชำระภายใน 17 ธ.ค. 2569 16:11'), findsOneWidget);
    });

    testWidgets('payment_due_at null -> no due line', (tester) async {
      await _pump(tester, orderSummaryFixture(paymentDueAt: null));
      expect(find.textContaining('โปรดชำระภายใน'), findsNothing);
    });

    testWidgets('🔴 due date long past but the flag is false -> still '
        'awaiting payment, with the due line (display value, no clock)', (
      tester,
    ) async {
      await _pump(
        tester,
        orderSummaryFixture(
          paymentDueAt: DateTime(2001, 1, 2, 3, 4),
          isPaymentOverdue: false,
        ),
      );
      expect(find.text('รอชำระเงิน'), findsOneWidget);
      expect(find.text('โปรดชำระภายใน 2 ม.ค. 2544 03:04'), findsOneWidget);
    });

    testWidgets('overdue card has no due line', (tester) async {
      await _pump(
        tester,
        orderSummaryFixture(
          paymentDueAt: DateTime(2026, 12, 17, 16, 11),
          isPaymentOverdue: true,
        ),
      );
      expect(find.text('หมดเวลาชำระ'), findsOneWidget);
      expect(find.textContaining('โปรดชำระภายใน'), findsNothing);
    });

    test('the new line prefixes are exactly the A8 wording', () {
      expect(AppStrings.ordersShippedAtPrefix, 'จัดส่งเมื่อ ');
      expect(AppStrings.ordersPayByPrefix, 'โปรดชำระภายใน ');
    });
  });

  group('unknown status — neutral, no way in', () {
    testWidgets('null status: neutral badge, only the order-number copy '
        'button', (tester) async {
      await _pump(tester, orderSummaryFixture(status: null));
      expect(tester.takeException(), isNull);
      expect(find.text('สถานะอื่น ๆ'), findsOneWidget);
      expect(_tooltips(tester), {AppStrings.ordersCopyOrderNoTooltip});
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);
    });
  });

  group('closed world of what can be pressed on a card', () {
    // Every display status, built from a row that fills every field the
    // card might render — so a status that grew a button shows it here.
    OrderSummary full(OrderStatus? status, {OrderPaymentStatus? payment}) =>
        orderSummaryFixture(
          status: status,
          paymentStatus: payment,
          carrier: 'Kerry',
          trackingNo: 'KE1',
          shippedAt: DateTime(2026, 12, 14, 9),
          paymentDueAt: DateTime(2026, 12, 17, 16, 11),
          cancellationReason: 'x',
        );
    final allStates = <OrderSummary>[
      full(OrderStatus.awaitingPayment),
      orderSummaryFixture(isPaymentOverdue: true),
      full(OrderStatus.paymentReview),
      full(OrderStatus.awaitingShipment),
      full(OrderStatus.cancelled, payment: OrderPaymentStatus.rejected),
      full(OrderStatus.shipped),
      full(OrderStatus.completed),
      full(OrderStatus.cancelled, payment: OrderPaymentStatus.verified),
      full(OrderStatus.refunded),
      full(OrderStatus.disputed),
      full(null),
    ];

    test('the fixtures really cover every display status', () {
      final covered = allStates
          .map(
            (o) => orderDisplayStatusOf(
              status: o.status,
              paymentStatus: o.paymentStatus,
              isPaymentOverdue: o.isPaymentOverdue,
            ),
          )
          .toSet();
      expect(covered, OrderDisplayStatus.values.toSet());
    });

    testWidgets('only copy buttons — and "ไปชำระเงิน" on the two waiting-for-'
        'payment states, nowhere else — no "report a problem", no '
        '"received" — in any state', (tester) async {
      for (final order in allStates) {
        await _pump(tester, order);
        final display = orderDisplayStatusOf(
          status: order.status,
          paymentStatus: order.paymentStatus,
          isPaymentOverdue: order.isPaymentOverdue,
        );
        final canPay =
            display == OrderDisplayStatus.awaitingPayment ||
            display == OrderDisplayStatus.paymentOverdue;
        final allowed = {
          AppStrings.ordersCopyOrderNoTooltip,
          AppStrings.ordersCopyTrackingTooltip,
        };
        expect(_tooltips(tester).difference(allowed), isEmpty);
        // The one button a card can have, by name.
        expect(
          find.byType(ElevatedButton),
          canPay ? findsOneWidget : findsNothing,
          reason: '$display',
        );
        expect(
          find.text(AppStrings.paymentEntryCta),
          canPay ? findsOneWidget : findsNothing,
          reason: '$display',
        );
        expect(find.byType(FilledButton), findsNothing);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.byType(TextButton), findsNothing);
        // Every tap target is a copy IconButton or that one button (each
        // renders one InkWell) — the card itself is not tappable.
        expect(
          find.byType(InkWell).evaluate().length,
          find.byType(IconButton).evaluate().length +
              find.byType(ElevatedButton).evaluate().length,
          reason: '$display',
        );
        // The DISPUTED label and the 7-day notice are text, not "แจ้งปัญหา"
        // / "ได้รับสินค้า" actions — and say neither.
        expect(find.textContaining('แจ้งปัญหา'), findsNothing);
        // The 7-day notice itself says "หลังได้รับสินค้า" (ADR-0038 A1-D3) — it is
        // text, not an action; any OTHER text with the phrase is still caught.
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is Text &&
                (w.data ?? '').contains('ได้รับสินค้า') &&
                w.data != AppStrings.ordersShippedProblemNote,
          ),
          findsNothing,
        );
        expect(find.textContaining('ยืนยันการรับ'), findsNothing);
      }
    });

    testWidgets('AC-11 — every display status with a shipped_at shows '
        '"จัดส่งเมื่อ <date>" exactly once; without one, never', (
      tester,
    ) async {
      for (final order in allStates) {
        final display = orderDisplayStatusOf(
          status: order.status,
          paymentStatus: order.paymentStatus,
          isPaymentOverdue: order.isPaymentOverdue,
        );
        // with shipped_at (the `full` rows carry one; the bare overdue row
        // is rebuilt with it)
        final withDate = orderSummaryFixture(
          status: order.status,
          paymentStatus: order.paymentStatus,
          isPaymentOverdue: order.isPaymentOverdue,
          shippedAt: DateTime(2026, 12, 14, 9),
        );
        await _pump(tester, withDate);
        expect(
          find.text('จัดส่งเมื่อ 14 ธ.ค. 2569'),
          findsOneWidget,
          reason: '$display with shipped_at',
        );
        final without = orderSummaryFixture(
          status: order.status,
          paymentStatus: order.paymentStatus,
          isPaymentOverdue: order.isPaymentOverdue,
        );
        await _pump(tester, without);
        expect(
          find.textContaining('จัดส่งเมื่อ'),
          findsNothing,
          reason: '$display without shipped_at',
        );
      }
    });

    testWidgets('COMPLETED has exactly the two copy buttons (order number, '
        'tracking) and nothing else', (tester) async {
      await _pump(tester, full(OrderStatus.completed));
      expect(find.byType(IconButton), findsNWidgets(2));
      expect(_tooltips(tester), {
        AppStrings.ordersCopyOrderNoTooltip,
        AppStrings.ordersCopyTrackingTooltip,
      });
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

  group('"ไปชำระเงิน" — the way in to the payment page (A12-D6, AC-18)', () {
    // The real route table would build the real payment screen (and need its
    // providers); a stand-in route with the SAME path and name shows what the
    // card actually passed.
    Widget cardApp(OrderSummary order, void Function(GoRouter r) onRouter) =>
        routedApp(
          routes: [
            GoRoute(
              path: AppRoutes.onboardingPath,
              builder: (_, _) => Scaffold(
                body: SingleChildScrollView(child: OrderCard(order: order)),
              ),
            ),
            GoRoute(
              path: AppRoutes.orderPaymentPath,
              name: AppRoutes.orderPaymentName,
              builder: (_, state) => Text(
                'PAYMENT_STUB ${state.pathParameters[AppRoutes.orderIdParam]} '
                'extra=${state.extra}',
              ),
            ),
          ],
          onRouter: onRouter,
        );

    // Every display status once: the button's presence is a property of the
    // status, so this walks the whole enum.
    final byStatus = <OrderDisplayStatus, OrderSummary>{
      OrderDisplayStatus.awaitingPayment: orderSummaryFixture(),
      OrderDisplayStatus.paymentOverdue: orderSummaryFixture(
        isPaymentOverdue: true,
      ),
      OrderDisplayStatus.paymentReview: orderSummaryFixture(
        status: OrderStatus.paymentReview,
      ),
      OrderDisplayStatus.awaitingShipment: orderSummaryFixture(
        status: OrderStatus.awaitingShipment,
      ),
      OrderDisplayStatus.paymentRejected: orderSummaryFixture(
        status: OrderStatus.cancelled,
        paymentStatus: OrderPaymentStatus.rejected,
        cancellationReason: 'x',
      ),
      OrderDisplayStatus.shipped: orderSummaryFixture(
        status: OrderStatus.shipped,
      ),
      OrderDisplayStatus.completed: orderSummaryFixture(
        status: OrderStatus.completed,
      ),
      OrderDisplayStatus.cancelled: orderSummaryFixture(
        status: OrderStatus.cancelled,
      ),
      OrderDisplayStatus.refunded: orderSummaryFixture(
        status: OrderStatus.refunded,
      ),
      OrderDisplayStatus.disputed: orderSummaryFixture(
        status: OrderStatus.disputed,
      ),
      OrderDisplayStatus.other: orderSummaryFixture(status: null),
    };

    test('the table covers every display status', () {
      expect(byStatus.keys.toSet(), OrderDisplayStatus.values.toSet());
    });

    for (final entry in byStatus.entries) {
      final pays =
          entry.key == OrderDisplayStatus.awaitingPayment ||
          entry.key == OrderDisplayStatus.paymentOverdue;
      testWidgets('${entry.key}: ${pays ? 'has' : 'has NO'} the button', (
        tester,
      ) async {
        await tester.pumpWidget(cardApp(entry.value, (_) {}));
        await tester.pumpAndSettle();
        expect(
          find.text(AppStrings.paymentEntryCta),
          pays ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('🔴 pressing it opens /orders/<the API\'s id>/payment with '
        'nothing in `extra`; back returns to the card', (tester) async {
      late GoRouter router;
      await tester.pumpWidget(
        cardApp(
          orderSummaryFixture(id: 'id-from-the-api-3'),
          (r) => router = r,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppStrings.paymentEntryCta));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/orders/id-from-the-api-3/payment');
      expect(router.state.extra, isNull);
      expect(
        find.text('PAYMENT_STUB id-from-the-api-3 extra=null'),
        findsOneWidget,
      );

      router.pop();
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.paymentEntryCta), findsOneWidget);
      expect(find.text('PN-261216-0001'), findsOneWidget);
    });

    testWidgets('an OVERDUE card opens the same page the same way (A12-D3: '
        'the buyer can still say "ฉันโอนแล้ว" there)', (tester) async {
      late GoRouter router;
      await tester.pumpWidget(
        cardApp(
          orderSummaryFixture(id: 'late-1', isPaymentOverdue: true),
          (r) => router = r,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.paymentEntryCta));
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), '/orders/late-1/payment');
    });

    testWidgets('the button is the accent pill under the app theme and a '
        'real 48 dp target', (tester) async {
      await tester.pumpWidget(cardApp(orderSummaryFixture(), (_) {}));
      await tester.pumpAndSettle();
      final button = find.byType(ElevatedButton);
      final material = tester.widget<Material>(
        find.descendant(of: button, matching: find.byType(Material)).first,
      );
      expect(material.color, AppColors.accent);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    });

    testWidgets('320 px wide at 2.0x text: the button is whole and on screen', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(cardApp(orderSummaryFixture(), (_) {}));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final rect = tester.getRect(find.byType(ElevatedButton));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
      expect(find.text(AppStrings.paymentEntryCta), findsOneWidget);
    });
  });
}
