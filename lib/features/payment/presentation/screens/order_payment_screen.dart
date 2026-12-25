import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/catalog/order_display_status.dart';
import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/router/app_navigation.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/widgets/app_status_view.dart';
import '../../../../core/widgets/glass_circle_button.dart';
import '../../../../core/widgets/orders_support_notice.dart';
import '../../../orders/presentation/orders_error_display.dart';
import '../../domain/entities/order_payment.dart';
import '../payment_error_display.dart';
import '../payment_view_kind.dart';
import '../providers/order_payment_view_model.dart';
import '../providers/payment_countdown_provider.dart';
import '../state/order_payment_snapshot.dart';
import '../widgets/payment_checking_view.dart';
import '../widgets/payment_claim_section.dart';
import '../widgets/payment_notice_view.dart';
import '../widgets/payment_pending_view.dart';

/// SCR-08 — `/orders/:orderId/payment`: how to pay for an order by bank
/// transfer. Everything on it comes from `GET /orders/{order_id}/payment`
/// (`ADR-0035` A11-D3/A12-D6); the route carries only the order id.
///
/// The only thing here that acts is "ฉันโอนแล้ว" (`POST …/payment/claim`),
/// and only on the two faces where [paymentCanClaim] holds — payable and
/// overdue. Its state lives in `orderPaymentClaimViewModelProvider`.
///
/// 🔴 Coming back to the app reloads, always (A12-D6): the answer on screen
/// may be an hour old and the server — not this widget — says whether the
/// order has timed out since. The reload also builds a fresh snapshot, so the
/// countdown is re-anchored on the new answer.
class OrderPaymentScreen extends ConsumerStatefulWidget {
  const OrderPaymentScreen({required this.orderId, super.key});

  final String orderId;

  @override
  ConsumerState<OrderPaymentScreen> createState() => _OrderPaymentScreenState();
}

class _OrderPaymentScreenState extends ConsumerState<OrderPaymentScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) _notifier.refresh();
  }

  OrderPaymentViewModel get _notifier =>
      ref.read(orderPaymentViewModelProvider(widget.orderId).notifier);

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(orderPaymentViewModelProvider(widget.orderId));

    // A reload that failed while an answer is on screen: keep the answer and
    // say so on the side (same intent as the orders tab).
    ref.listen(orderPaymentViewModelProvider(widget.orderId), (_, next) {
      final value = next.value;
      if (value != null &&
          next.hasError &&
          !next.isLoading &&
          // A payable page already covers a failed reload with the
          // "checking" face; the side note is for the other faces.
          paymentViewKindOf(value.payment) != PaymentViewKind.pending &&
          !isOrderNotFound(next.error) &&
          !isPaymentDestinationNotConfigured(next.error)) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text(AppStrings.paymentErrorTitle)),
          );
      }
    });

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leadingWidth: AppSpacing.lg + GlassCircleButton.hitArea,
        leading: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.lg),
          child: GlassCircleButton(
            icon: Icons.arrow_back,
            tooltip: AppStrings.checkoutBackButtonTooltip,
            onPressed: () => context.popOrGoHome(),
          ),
        ),
        title: const Text(AppStrings.paymentTitle),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // The reload on coming back (or on reaching zero) is visible: the
            // page still shows its last answer while it runs.
            if (async.isLoading && async.hasValue)
              const LinearProgressIndicator(
                semanticsLabel: AppStrings.paymentUpdatingLabel,
              ),
            Expanded(child: _body(async)),
          ],
        ),
      ),
    );
  }

  Widget _body(AsyncValue<OrderPaymentSnapshot> async) {
    // A reload in flight keeps the error it is replacing, so a 404/503 does
    // not flash the stale account back while the buyer pulls to refresh.
    final error = async.hasError ? async.error : null;

    // These two answers win over a stale snapshot underneath: the server has
    // just said the order is gone / the shop has no account, and showing the
    // last good account would contradict it.
    if (isOrderNotFound(error)) return _notFound();
    if (isPaymentDestinationNotConfigured(error)) {
      return _scrollable(
        const PaymentNoticeView(
          orderNo: null,
          status: OrderDisplayStatus.awaitingPayment,
          message: AppStrings.paymentNotConfiguredNotice,
        ),
      );
    }

    final snapshot = async.value;
    if (snapshot != null) return _loaded(snapshot.payment, async.isLoading);
    // 🔴 A request in flight wins over the error it is replacing: "ลองใหม่"
    // on the first load's error face must show that something is happening,
    // not the same face again (critic round 2, N-2).
    if (async.isLoading || error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return _failed(error);
  }

  Widget _loaded(OrderPayment payment, bool reloading) {
    final kind = paymentViewKindOf(payment);
    final display = orderDisplayStatusOf(
      status: payment.status,
      paymentStatus: payment.paymentStatus,
      isPaymentOverdue: payment.isPaymentOverdue,
    );
    // 🔴 One decision for every face: [paymentCanClaim] says whether the
    // button exists here, and each face below just places what it is given.
    final Widget? claim = paymentCanClaim(kind)
        ? PaymentClaimSection(orderId: widget.orderId)
        : null;
    return switch (kind) {
      PaymentViewKind.pending => _scrollable(
        Consumer(
          builder: (context, ref, _) {
            final clock = ref.watch(paymentCountdownProvider(widget.orderId));
            // 🔴 Clock at zero or last reload failed: no account, no amount.
            if (clock.checking) {
              return PaymentCheckingView(
                onRetry: reloading ? null : () => _notifier.refresh(),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PaymentPendingView(
                  payment: payment,
                  bank: payment.bankTransfer!,
                  remaining: clock.remaining,
                ),
                if (claim != null) ...[
                  const SizedBox(height: AppSpacing.xl),
                  claim,
                ],
              ],
            );
          },
        ),
      ),
      PaymentViewKind.overdue => _scrollable(
        PaymentNoticeView(
          orderNo: payment.orderNo,
          status: display,
          message: AppStrings.paymentOverdueNotice,
          action: claim,
        ),
      ),
      PaymentViewKind.notReady => _scrollable(
        PaymentNoticeView(
          orderNo: payment.orderNo,
          status: display,
          message: AppStrings.paymentNotConfiguredNotice,
          action: claim,
        ),
      ),
      PaymentViewKind.review => _scrollable(
        PaymentNoticeView(
          orderNo: payment.orderNo,
          status: display,
          message: AppStrings.paymentReviewNotice,
          action: claim,
        ),
      ),
      PaymentViewKind.rejected => _scrollable(
        PaymentNoticeView(
          orderNo: payment.orderNo,
          status: display,
          reason: payment.cancellationReason,
          action: claim,
        ),
      ),
      PaymentViewKind.other => _scrollable(
        PaymentNoticeView(
          orderNo: payment.orderNo,
          status: display,
          action: claim,
        ),
      ),
    };
  }

  Widget _notFound() => _scrollable(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppStatusView(
          icon: Icons.search_off_rounded,
          title: AppStrings.paymentNotFoundTitle,
          body: AppStrings.paymentNotFoundBody,
          actionLabel: AppStrings.paymentNotFoundCta,
          actionIcon: Icons.receipt_long_outlined,
          onAction: () => context.go(AppRoutes.ordersPath),
        ),
        const SizedBox(height: AppSpacing.lg),
        const OrdersSupportNotice(margin: EdgeInsets.zero),
      ],
    ),
  );

  Widget _failed(Object error) => _scrollable(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppStatusView(
          icon: Icons.wifi_off_rounded,
          tone: AppStatusTone.error,
          title: AppStrings.paymentErrorTitle,
          body: ordersErrorMessageFor(error),
          actionLabel: AppStrings.ordersErrorRetryCta,
          actionIcon: Icons.refresh_rounded,
          onAction: () => ref
              .read(orderPaymentViewModelProvider(widget.orderId).notifier)
              .retry(),
        ),
        const SizedBox(height: AppSpacing.lg),
        const OrdersSupportNotice(margin: EdgeInsets.zero),
      ],
    ),
  );

  Widget _scrollable(Widget child) => RefreshIndicator(
    onRefresh: () => _notifier.refresh(),
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [child],
    ),
  );
}
