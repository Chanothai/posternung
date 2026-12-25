import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_nav_bar.dart';
import '../../../../core/widgets/app_status_view.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/tab_back_to_home_scope.dart';
import '../../domain/entities/paginated_orders.dart';
import '../orders_error_display.dart';
import '../providers/orders_view_model.dart';
import '../widgets/order_card.dart';
import '../../../../core/widgets/orders_support_notice.dart';

/// SCR-09 (small version, `ADR-0035` A7) — the orders tab: the buyer's own
/// orders from `GET /orders`, newest first. No detail page, no polling, and
/// no clock: "overdue" is whatever the server said when it answered.
class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersViewModelProvider);

    // A refresh that failed while orders are on screen: keep the list and
    // say so on the side, instead of swapping it for the error page. Only
    // while this tab is the page in front: a claim on the payment page above
    // reloads this list too, and the one `ScaffoldMessenger` would put the
    // note on that page (SCR-08 L-10).
    ref.listen(ordersViewModelProvider, (_, next) {
      if (next.hasValue &&
          next.hasError &&
          !next.isLoading &&
          (ModalRoute.of(context)?.isCurrent ?? true)) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text(AppStrings.ordersErrorTitle)),
          );
      }
    });

    return TabBackToHomeScope(
      child: Scaffold(
        backgroundColor: AppColors.surfaceDark,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const AppGradientBackground(),
            SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      AppStrings.ordersTitle,
                      style: AppTextStyles.appBarTitle,
                    ),
                  ),
                  // Always visible — also when the list failed to load,
                  // which is when the buyer most needs a human (AC-4).
                  const OrdersSupportNotice(),
                  const SizedBox(height: AppSpacing.md),
                  Expanded(
                    child: orders.when(
                      // A failure stacked on a previous list keeps the list
                      // (the SnackBar above reports it); only "no data at
                      // all" gets the error page.
                      skipError: true,
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) => _Scrollable(
                        onRefresh: () => ref
                            .read(ordersViewModelProvider.notifier)
                            .refresh(),
                        child: AppStatusView(
                          icon: Icons.wifi_off_rounded,
                          tone: AppStatusTone.error,
                          title: AppStrings.ordersErrorTitle,
                          body: ordersErrorMessageFor(error),
                          actionLabel: AppStrings.ordersErrorRetryCta,
                          actionIcon: Icons.refresh_rounded,
                          onAction: () => ref
                              .read(ordersViewModelProvider.notifier)
                              .retry(),
                        ),
                      ),
                      data: (page) => page.items.isEmpty
                          ? _Scrollable(
                              onRefresh: () => ref
                                  .read(ordersViewModelProvider.notifier)
                                  .refresh(),
                              child: const AppStatusView(
                                icon: Icons.receipt_long_outlined,
                                title: AppStrings.ordersEmptyTitle,
                                body: AppStrings.ordersEmptyBody,
                              ),
                            )
                          : _OrdersList(
                              page: page,
                              onRefresh: () => ref
                                  .read(ordersViewModelProvider.notifier)
                                  .refresh(),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: const AppBottomNavBar(),
      ),
    );
  }
}

/// A single child that can still be pulled to refresh (an empty/error state
/// has no list to overscroll).
class _Scrollable extends StatelessWidget {
  const _Scrollable({required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [child],
      ),
    );
  }
}

class _OrdersList extends StatelessWidget {
  const _OrdersList({required this.page, required this.onRefresh});

  final PaginatedOrders page;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final truncated = page.isTruncated;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        itemCount: page.items.length + (truncated ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          if (index == page.items.length) {
            return Text(
              '${AppStrings.ordersTruncatedPrefix}${page.items.length}'
              '${AppStrings.ordersTruncatedMiddle}${page.total}'
              '${AppStrings.ordersTruncatedSuffix}',
              style: AppTextStyles.statusBody,
              textAlign: TextAlign.center,
            );
          }
          return OrderCard(order: page.items[index]);
        },
      ),
    );
  }
}
