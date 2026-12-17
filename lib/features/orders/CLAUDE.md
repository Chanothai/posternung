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
  entities/      order_summary · paginated_orders · order_payment_status · order_display_status
  repositories/  orders_repository.dart
  usecases/      get_my_orders.dart               # limit 100, offset 0
presentation/
  orders_error_display.dart                        # ADR-0017 allowlist mapper
  providers/     orders_providers.dart (DI) · orders_view_model.dart (AsyncNotifier)
  screens/       orders_screen.dart
  widgets/       order_card · order_status_badge · orders_support_notice · copy_icon_button
```

`OrderStatus` itself lives in `core/catalog/order_status.dart` (shared with
`checkout/`). Errors reuse `core/error/order_exception.dart`.

## Things worth knowing before touching this feature

- 🔴 **The badge is derived, not read.** `orderDisplayStatusOf(status,
  paymentStatus, isPaymentOverdue)` (`domain/entities/order_display_status.dart`)
  is the only place that decides it. "Payment rejected" is `CANCELLED` **+**
  `payment_status = REJECTED` — a `CANCELLED` with any other payment state is
  the neutral badge and must never say "rejected" (A7 Alternatives #3).
  Since `ADR-0035` A8-D1 the closed states have their own badges: COMPLETED
  "คำสั่งซื้อสำเร็จ" · CANCELLED (payment ≠ REJECTED) "ยกเลิกแล้ว" · REFUNDED
  "คืนเงินแล้ว" (**even when payment is REJECTED**) · DISPUTED "อยู่ระหว่างตรวจสอบปัญหา".
  `other` = only a status this build doesn't know. CANCELLED/REFUNDED never show
  `cancellation_reason`. COMPLETED shows carrier + tracking + 7-day notice like
  SHIPPED; DISPUTED shows tracking + ship date, no notice. Every date goes
  through `core/utils/date_formatter.dart` (`17 ธ.ค. 2569`); the awaiting-payment
  card shows "โปรดชำระภายใน <date time>" (display only — never a countdown).
- 🔴 **"หมดเวลาชำระ" is the server's word.** `is_payment_overdue` is computed
  with the server clock and nothing was cancelled or released (A7-D3, BL-193).
  The note says "ยังไม่ถูกยกเลิกในระบบ"; never write "ยกเลิกแล้ว"/"ปล่อยของแล้ว",
  and never compare `payment_due_at` with `DateTime.now()` (`security-baseline` §4).
- 🔴 **`cancellation_reason` is shown verbatim** when payment was rejected —
  it is the admin's text for the buyer (A7-D2). Null → badge only.
- `total_amount` is a decimal **string**; format it with `formatThbDecimal`
  (string-only, never via `double`).
- The only tappable things on a card are the copy buttons (order number,
  tracking number); the page has the LINE `@frameshine` notice
  (`AppStrings.supportLineId`, same account as the PDPA channel) with a copy
  button — no `url_launcher`. Tests lock that closed set.
- Reachable at `AppRoutes.ordersPath` behind `AuthGate`; system back goes to
  `/home` (`TabBackToHomeScope`, `ADR-0037` A4-D2 #6).
- 🔴 **Never route `OrderCreatedView` here without re-reading `ADR-0037` A4-D1**
  — the order a buyer just placed must be on this list before it points here;
  `OrderCreatedView`'s only button still goes to `/home`.
- The list asks for one page of 100; if `total > items.length` the screen says
  "แสดง N รายการล่าสุด". No load-more by design (small version).
- Until `SCR-08` lands nothing writes `PAYMENT_REVIEW`, so on a device only
  "รอชำระเงิน" and "หมดเวลาชำระ" are reachable — the other states are proven by
  tests only.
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
