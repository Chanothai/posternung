import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/theme/app_colors.dart';
import 'package:posternung/features/orders/domain/entities/order_display_status.dart';
import 'package:posternung/features/orders/presentation/widgets/order_status_badge.dart';

import '../../../../support/router_harness.dart';

Future<void> _pump(WidgetTester tester, OrderDisplayStatus status) async {
  await tester.pumpWidget(
    routedApp(
      routes: routesHosting(
        Scaffold(
          body: Center(child: OrderStatusBadge(status: status)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // A8-D6: the colour set is literal here, not read back through
  // `OrderStatusBadge.tintOf` — a swap inside the badge must turn this red.
  const expectedTint = <OrderDisplayStatus, Color>{
    OrderDisplayStatus.awaitingPayment: AppColors.accent,
    OrderDisplayStatus.paymentReview: AppColors.accent,
    OrderDisplayStatus.awaitingShipment: AppColors.accent,
    OrderDisplayStatus.shipped: AppColors.accent,
    OrderDisplayStatus.completed: AppColors.accent,
    OrderDisplayStatus.paymentOverdue: AppColors.accentRed,
    OrderDisplayStatus.paymentRejected: AppColors.accentRed,
    OrderDisplayStatus.cancelled: AppColors.placeholderGray,
    OrderDisplayStatus.refunded: AppColors.placeholderGray,
    OrderDisplayStatus.disputed: AppColors.placeholderGray,
    OrderDisplayStatus.other: AppColors.placeholderGray,
  };

  test('the table covers every display status', () {
    expect(expectedTint.keys.toSet(), OrderDisplayStatus.values.toSet());
  });

  test('every status has its own distinct-or-justified icon: rejected and '
      'cancelled are not the same glyph', () {
    expect(
      OrderStatusBadge.iconOf(OrderDisplayStatus.paymentRejected),
      isNot(OrderStatusBadge.iconOf(OrderDisplayStatus.cancelled)),
    );
    final icons = OrderDisplayStatus.values
        .map(OrderStatusBadge.iconOf)
        .toSet();
    expect(icons.length, OrderDisplayStatus.values.length);
  });

  for (final status in OrderDisplayStatus.values) {
    testWidgets('$status paints its border in the A8-D6 colour and leads '
        'with an icon hidden from semantics', (tester) async {
      await _pump(tester, status);

      final box =
          tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: find.byType(OrderStatusBadge),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect((box.border! as Border).top.color, expectedTint[status]);

      final icon = find.descendant(
        of: find.byType(OrderStatusBadge),
        matching: find.byType(Icon),
      );
      expect(icon, findsOneWidget);
      expect(
        find.ancestor(of: icon, matching: find.byType(ExcludeSemantics)),
        findsOneWidget,
      );
      // The label is still words — the icon is never the only signal.
      expect(find.text(OrderStatusBadge.labelOf(status)), findsOneWidget);
    });
  }

  testWidgets('rejected is red and cancelled is grey — the two never swap', (
    tester,
  ) async {
    expect(
      OrderStatusBadge.tintOf(OrderDisplayStatus.paymentRejected),
      AppColors.accentRed,
    );
    expect(
      OrderStatusBadge.tintOf(OrderDisplayStatus.cancelled),
      AppColors.placeholderGray,
    );
  });
}
