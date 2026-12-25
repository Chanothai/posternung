import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/design_system/app_spacing.dart';
import 'package:posternung/core/widgets/orders_support_notice.dart';

import '../../support/router_harness.dart';

void main() {
  Future<double> leftEdge(WidgetTester tester, Widget notice) async {
    await tester.pumpWidget(
      routedApp(routes: routesHosting(Scaffold(body: notice))),
    );
    return tester
        .getTopLeft(
          find
              .descendant(
                of: find.byType(OrdersSupportNotice),
                matching: find.byType(DecoratedBox),
              )
              .first,
        )
        .dx;
  }

  testWidgets('default keeps the orders tab\'s horizontal inset', (
    tester,
  ) async {
    expect(await leftEdge(tester, const OrdersSupportNotice()), AppSpacing.lg);
  });

  testWidgets('a screen that pads its own content can ask for no inset', (
    tester,
  ) async {
    expect(
      await leftEdge(
        tester,
        const OrdersSupportNotice(margin: EdgeInsets.zero),
      ),
      0,
    );
  });
}
