import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../orders/presentation/providers/orders_view_model.dart';
import '../state/order_payment_claim_state.dart';
import 'order_payment_view_model.dart';

/// The "ฉันโอนแล้ว" button's state — one per order (family).
///
/// Separate from [OrderPaymentViewModel] on purpose: the page's answer is
/// replaced by every reload, and a reload landing while the claim is on its
/// way must not make the button pressable again. The numbering of requests
/// and what each outcome does to the page stay in that view model; this one
/// only says where the button is and, on success, tells the orders tab its
/// list is out of date.
class OrderPaymentClaimViewModel extends Notifier<PaymentClaimState> {
  OrderPaymentClaimViewModel(this._orderId);

  final String _orderId;

  @override
  PaymentClaimState build() => const PaymentClaimIdle();

  /// Pressing while a claim is already on its way does nothing.
  Future<void> submit() async {
    if (state is PaymentClaimSubmitting) return;
    // Held until the claim settles, so that leaving the page mid-press still
    // reloads the orders list below it.
    final keepAlive = ref.keepAlive();
    try {
      state = const PaymentClaimSubmitting();
      final outcome = await ref
          .read(orderPaymentViewModelProvider(_orderId).notifier)
          .claim();
      if (!ref.mounted) return;
      state = switch (outcome) {
        PaymentClaimOutcome.rateLimited => const PaymentClaimFailed(
          PaymentClaimFailure.rateLimited,
        ),
        PaymentClaimOutcome.failed => const PaymentClaimFailed(
          PaymentClaimFailure.failed,
        ),
        PaymentClaimOutcome.applied ||
        PaymentClaimOutcome.reloaded ||
        PaymentClaimOutcome.notFound => const PaymentClaimIdle(),
      };
      // The order may have moved on the server: the orders tab (still open
      // under this page when the buyer came from a card) must read it again.
      // Everything but a 429 counts — 200, a 409 (it already moved), a 404,
      // and an outcome nobody knows (the network died; the server may have
      // taken it). A 429 changed nothing.
      if (outcome != PaymentClaimOutcome.rateLimited) {
        ref.invalidate(ordersViewModelProvider);
      }
    } finally {
      keepAlive.close();
    }
  }
}

/// 🔴 `autoDispose` like its sibling: nothing about a claim outlives the page
/// (`test/core/riverpod_lifetime_test.dart` lists the stateful providers).
final orderPaymentClaimViewModelProvider = NotifierProvider.autoDispose
    .family<OrderPaymentClaimViewModel, PaymentClaimState, String>(
      OrderPaymentClaimViewModel.new,
    );
