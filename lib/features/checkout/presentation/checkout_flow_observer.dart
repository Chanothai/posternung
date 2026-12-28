import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/router/app_routes.dart';
import 'providers/checkout_flow_provider.dart';

/// Ends the checkout flow when the user actually leaves
/// [AppRoutes.checkoutPath] — and only then, by any way out: pop (on-screen
/// button, Android back, iOS gesture) or remove (a `go()` that drops the
/// page). Same shape and reasoning as `OtpFlowObserver`
/// (`features/auth/presentation/otp_flow_observer.dart`) — see its doc for
/// what fires on a `GoRouter.refresh()` versus a real departure; neither
/// fires on a rebuild that never left the route.
///
/// Covers leaving by success too: `OrderCreatedView`'s "กลับหน้าแรก" does
/// `context.go(homePath)`, and "ไปชำระเงิน" does `go(orders)` — both unwind the
/// pushed `/checkout` route, which this observer sees as a pop or a remove —
/// no separate "clear on success" call needed.
class CheckoutFlowObserver extends NavigatorObserver {
  CheckoutFlowObserver(this._ref) {
    _ref.onDispose(() => _disposed = true);
  }

  final Ref _ref;
  bool _disposed = false;

  /// `/checkout` is now on the stack — from here on a reserve response for
  /// another poster is dropped instead of replacing this flow (`ADR-0037`
  /// A7-D1).
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_disposed || route.settings.name != AppRoutes.checkoutName) return;
    _ref.read(checkoutFlowProvider.notifier).markCheckoutOpened();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _endFlowIfLeaving(route);

  /// `go()` / `router.go(...)` does not pop a page it drops from the stack —
  /// the navigator reports it as removed.
  /// `OrderCreatedView`'s "ไปชำระเงิน" does exactly that (`go(orders)` then push the payment page), and with only [didPop] the
  /// flow — and its reservation timer — outlived `/checkout` for the whole
  /// session (SCR-08 H-2). A `refresh()` that rebuilds the same page reports
  /// none of these, so a rebuild still never ends the flow.
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _endFlowIfLeaving(route);

  void _endFlowIfLeaving(Route<dynamic> route) {
    if (_disposed || route.settings.name != AppRoutes.checkoutName) return;

    // Synchronous, unlike the clear below: from this instant the flow is no
    // longer in use, so another poster's response may replace it.
    _ref.read(checkoutFlowProvider.notifier).markCheckoutClosed();

    // Deferred by one event-loop turn — writing to a provider mid-build
    // throws in Riverpod, and a `go()`-driven pop is reported from inside
    // the navigator's own build (same fix `OtpFlowObserver` uses).
    final CheckoutFlowState? leaving = _ref.read(checkoutFlowProvider);
    Future<void>(() {
      if (_disposed) return;
      if (!identical(_ref.read(checkoutFlowProvider), leaving)) return;
      _ref.read(checkoutFlowProvider.notifier).clear();
    });
  }
}
