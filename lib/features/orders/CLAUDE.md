# lib/features/orders/

SCR-09 (small version, `ADR-0035` Amendment 7) — the orders tab of
`core/widgets/app_bottom_nav_bar.dart`: the buyer's own orders from
`GET /orders`, newest first. **List only** — no detail page, no polling, no
"report a problem" / "received" button (`ADR-0035` OD-2; AC-5/6/7 are out of
this round).

```
data/
  datasources/  orders_remote_data_source.dart   # GET /api/v1/orders?limit&offset (static const path)
  models/        order_summary_model.dart · paginated_orders_model.dart   # freezed DTOs
  repositories/  orders_repository_impl.dart
domain/
  entities/      order_summary · paginated_orders     # `OrderDisplayStatus`/`OrderPaymentStatus` live in core/catalog/
  repositories/  orders_repository.dart
  usecases/      get_my_orders.dart               # limit 100, offset 0
presentation/
  orders_error_display.dart                        # ADR-0017 allowlist mapper
  providers/     orders_providers.dart (DI) · orders_view_model.dart (AsyncNotifier)
  screens/       orders_screen.dart
  widgets/       order_card        # `OrderStatusBadge`/`OrdersSupportNotice`/`CopyIconButton` live in core/widgets/
```

`OrderStatus` itself lives in `core/catalog/order_status.dart` (shared with
`checkout/`); since SCR-08 `order_display_status.dart` + `order_payment_status.dart` sit beside it and the badge,
support notice and copy button sit in `core/widgets/`, because `payment/` reads them too. Errors reuse `core/error/order_exception.dart`.

## Things worth knowing before touching this feature

- 🔴 **The badge is derived, not read.** `orderDisplayStatusOf(status,
  paymentStatus, isPaymentOverdue)` (`core/catalog/order_display_status.dart`)
  is the only place that decides it. "Payment rejected" is `CANCELLED` **+**
  `payment_status = REJECTED` — a `CANCELLED` with any other payment state is
  the neutral badge and must never say "rejected" (A7 Alternatives #3).
  The closed states (COMPLETED · CANCELLED · REFUNDED · DISPUTED) have their own
  display status and badge — wording and per-status notes are in `ADR-0035` A8-D1
  to D3 and the `AppStrings.ordersStatus*` / `orders*Prefix` constants; `other`
  is only a status this build doesn't know. Every date goes through
  `core/utils/date_formatter.dart`.
- 🔴 **"หมดเวลาชำระ" is the server's word.** `is_payment_overdue` is computed
  with the server clock; while it is true the order is not cancelled yet, and the
  server cancels it later (`ADR-0035` A13-D1, `ADR-0034` A2). The note says it
  *will be* cancelled (A13-D5); never write "ยกเลิกแล้ว"/"ปล่อยของแล้ว",
  and never compare `payment_due_at` with `DateTime.now()` (`security-baseline` §4).
- 🔴 **`cancellation_reason` is shown verbatim** when payment was rejected —
  it is the admin's text for the buyer (A7-D2). Null → badge only.
- `total_amount` is a decimal **string**; format it with `formatThbDecimal`
  (string-only, never via `double`).
- The only tappable things on a card are the copy buttons (order number,
  tracking number) and — only on "รอชำระเงิน" / "หมดเวลาชำระ" — "ไปชำระเงิน"
  (`context.pushNamed(orderPayment, pathParameters: {id})`, nothing in `extra`;
  `OrderCard._canPay` is the one switch, an exhaustive `switch` over
  `OrderDisplayStatus`); the page has the LINE `@frameshine` notice
  (`AppStrings.supportLineId`, same account as the PDPA channel) with a copy
  button — no `url_launcher`. Tests lock that closed set.
- Reachable at `AppRoutes.ordersPath` behind `AuthGate`; system back goes to
  `/home` (`TabBackToHomeScope`, `ADR-0037` A4-D2 #6).
- 🔴 **Never route `OrderCreatedView` here without re-reading `ADR-0037` A4-D1**
  — the order a buyer just placed must be on this list before it points here.
  Today `CheckoutOrderCreatedView` does go through here: "ไปชำระเงิน" there goes to
  this tab and pushes the payment page on top, so back from payment is a list
  that reads the order fresh.
- The list asks for one page of 100; if `total > items.length` the screen says
  "แสดง N รายการล่าสุด". No load-more by design (small version).
- Since `SCR-08` C2 the buyer can reach `PAYMENT_REVIEW` from the app ("ฉันโอนแล้ว");
  `REJECTED`, shipped, etc. are still written only by the admin side, so those
  states are proven by tests.
- 🔴 **`ordersViewModelProvider` is `autoDispose` — the list's lifetime is the
  screen's.** It deliberately does not watch the session: `/orders` sits under
  `AuthGate`, and the router is a flat `GoRoute` tree, so leaving the tab or
  signing out unmounts the screen and drops the state. If the tab ever moves
  into a `StatefulShellRoute` (which keeps branches alive) this must be
  revisited — user B would see user A's list again.
- 🔴 **After every `await` in the view model, check `ref.mounted` before
  writing `state`** (`refresh()` / `retry()` do). A pull-to-refresh still in
  flight when the buyer switches tab otherwise throws
  `UnmountedRefException`. Same convention as
  `checkout/.../reserve_listing_view_model.dart`.
