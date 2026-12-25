# lib/features/payment/

SCR-08 slice **C1** (`ADR-0035` A12 · `ADR-0029` A3) — the payment page, **display only**: `/orders/:orderId/payment`
from `GET /orders/{order_id}/payment`. **Not here yet, on purpose:** the "ฉันโอนแล้ว" button and
`POST …/payment/claim` (not in the contract until GATE 2 — slice C2/A), any door into the page from checkout or
the orders list (C2), the terms checkbox (slice T), `payment_status`/`cancellation_reason` (A12-D4, additive at
GATE 2 — so a `CANCELLED` order reads "ยกเลิกแล้ว" here, never "ถูกปฏิเสธ").

```
data/
  datasources/  payment_remote_data_source.dart   # GET /api/v1/orders/{id}/payment · reads the `Date` header
  models/        order_payment_model · bank_transfer_model       # freezed DTOs, checked against the contract
  repositories/  payment_repository_impl.dart
domain/
  entities/      order_payment · bank_transfer_details
  repositories/  payment_repository.dart
  usecases/      get_order_payment.dart
presentation/
  payment_error_display.dart       # ORDER_NOT_FOUND / PAYMENT_DESTINATION_NOT_CONFIGURED code helpers (words for other failures: orders' mapper, reused)
  payment_view_kind.dart           # pending · overdue · notReady · review · other — from server fields only
  payment_number_format.dart       # display-only grouping; the copy buttons never see it
  providers/     payment_providers (DI + stopwatch factory) · order_payment_view_model (AsyncNotifier, autoDispose.family)
                 · payment_countdown_provider (clock + checking + foreground, autoDispose)
  state/         order_payment_snapshot.dart      # answer + the Stopwatch born with it
  screens/       order_payment_screen.dart
  widgets/       payment_pending_view · payment_checking_view · payment_notice_view · payment_copy_row
```

## Things worth knowing before touching this feature

- 🔴 **The account is memory-only and unnamed in code.** No literal bank name/number anywhere
  (`payment_no_leak_test.dart` scans for 9+ digit runs and bank names), `autoDispose` on both providers
  (`riverpod_lifetime_test.dart` canaries), no prefs/secure storage/`dart:io`, and **no logging at all** — this
  data source deliberately has no `logDebugDetail`/`debugDetail`: an error body on this path is where an account
  could one day be echoed (AC-8). The shared Dio's debug logger no longer prints error bodies for any route
  (`core/network/error_status_logger.dart`).
- 🔴 **"Checking" (`ADR-0035` A12-D6, critic round 1).** When the clock reaches zero, or a reload fails while the
  order is payable, `paymentCountdownProvider` reports `checking` and the screen swaps the pending view for
  `PaymentCheckingView` — a widget that is *given no payment data*, so it cannot show the account or the amount.
  It asks the server again on a 5 → 10 → 20 → 30 s back-off until an answer arrives; "overdue" still comes only
  from `is_payment_overdue`. A payable page with no clock (no `Date`/`payment_due_at`) asks every 60 s. Nothing
  asks once the screen is gone or while the app is not in front (`paymentAppForegroundProvider`). The wording of
  the checking face is **not yet owner-approved**.
- **Requests are numbered** (`OrderPaymentViewModel`): an answer older than the newest one already shown is
  dropped, whether it succeeded or failed. A reload keeps the old answer but flips to `AsyncLoading`, which the
  screen shows as a thin progress bar.
- 🔴 **Overdue is the server's word.** `paymentViewKindOf` reads `is_payment_overdue` and nothing else; the
  countdown (`remainingAtReceipt − stopwatch.elapsed`, both server clocks) only *displays*, and at zero it
  *asks again* — it never flips the page to "หมดเวลา". No `DateTime.now()`/own `Stopwatch(` in the feature except the
  one factory in `payment_providers.dart` (scan-enforced). No `Date` header → no clock row at all.
- 🔴 **Coming back to the app reloads, always** (`didChangeAppLifecycleState(resumed)`); the new answer carries a new
  stopwatch, which is the re-anchor.
- **Copy values are the API's strings**, never the drawn ones (`1111111111`, not `111-1-11111-1`; `1250.00`, not
  `฿1,250.00`). The amount is a decimal string end to end (`formatThbDecimal`).
- 404 `ORDER_NOT_FOUND` (not found *or* not yours — same answer, A7-D4), 503 `PAYMENT_DESTINATION_NOT_CONFIGURED`
  and `bank_transfer: null` on a payable order each have a face; every state the buyer cannot move on from alone
  ends with `OrdersSupportNotice` (LINE, copyable — AC-9). A 404/503 on a reload replaces a stale account on screen.
- The six owner-approved sentences are `AppStrings.payment*Notice/Hint`, pinned verbatim by
  `payment_wording_test.dart`. The overdue sentence names a "ฉันโอนแล้ว" button that does not exist until C2 — safe
  only because nothing links here yet.
- Shared with `orders/` and moved to `core/` for this: `OrderStatusBadge`, `OrdersSupportNotice`, `CopyIconButton`
  (`core/widgets/`), `OrderDisplayStatus`/`OrderPaymentStatus` (`core/catalog/`), `formatCountdownMmSs`
  (`core/utils/`).
