# lib/features/payment/

SCR-08 slices **C1 + C2** (`ADR-0035` A12 · `ADR-0029` A3) — the payment page `/orders/:orderId/payment`
from `GET /orders/{order_id}/payment`, and the buyer's "ฉันโอนแล้ว" (`POST …/payment/claim`, no body). Doors in:
"ไปชำระเงิน" on the order-created view (`checkout/` — it goes to the orders tab first and pushes the payment page
on top, so back is a freshly read list, not the stale "waiting" view) and on an order card (`orders/`), both by
route **name + path parameter**, nothing in `extra`. **Not here, on purpose:** the terms checkbox / `terms_version` (slice T), QR,
slip upload, a "are you sure?" dialog before the claim (not in the approved wording).

```
data/
  datasources/  payment_remote_data_source.dart   # GET …/payment and POST …/payment/claim · reads the `Date` header
  models/        order_payment_model · bank_transfer_model       # freezed DTOs, checked against the contract
  repositories/  payment_repository_impl.dart
domain/
  entities/      order_payment · bank_transfer_details
  repositories/  payment_repository.dart
  usecases/      get_order_payment · claim_order_payment
presentation/
  payment_error_display.dart       # ORDER_NOT_FOUND / PAYMENT_DESTINATION_NOT_CONFIGURED code helpers (words for other failures: orders' mapper, reused)
  payment_view_kind.dart           # pending · overdue · notReady · review · rejected · other — from server fields only
                                   # + paymentCanClaim(kind): the ONE switch for where "ฉันโอนแล้ว" exists
  payment_number_format.dart       # display-only grouping; the copy buttons never see it
  providers/     payment_providers (DI + stopwatch factory) · order_payment_view_model (AsyncNotifier, autoDispose.family)
                 · payment_countdown_provider (clock + checking + foreground, autoDispose)
                 · order_payment_claim_view_model (the button: idle · submitting · failed, autoDispose.family)
  state/         order_payment_snapshot.dart      # answer + the Stopwatch born with it
                 · order_payment_claim_state.dart # sealed: PaymentClaimIdle/Submitting/Failed(rateLimited|failed)
  screens/       order_payment_screen.dart
  widgets/       payment_pending_view · payment_checking_view · payment_notice_view · payment_copy_row
                 · payment_claim_section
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
  asks once the screen is gone or while the app is not in front (`paymentAppForegroundProvider`). 
- 🔴 **Which answer is shown — status first, sending order second** (`OrderPaymentViewModel._admit`). An order
  only moves forward (`AWAITING_PAYMENT` → `PAYMENT_REVIEW` → anything else), so: (1) an answer further along
  than anything received is always shown, however old its request (a claim's "under review" beats a GET sent after
  it and answered before it); (2) an answer behind what is known is always dropped (a late "pay now" never paints
  over "under review"; a claim's "under review" never pulls "confirmed" back); (3) at the same stage the newest
  request wins. A failure is dropped once the claim got its 200, otherwise it follows request order. The first
  load (`build()`), reloads, retries and the claim all go through the one `_admit`. 🔴 **A dropped answer must not
  leave the state `AsyncLoading`**: the last request in flight puts the last settled state back (`_unstick`) —
  the checking face only asks again while the state is not loading, so a stuck loading state stops it for good.
  A reload keeps the old answer but flips to `AsyncLoading` (thin progress bar); with **no** answer to keep (first
  load failed → "ลองใหม่") the screen shows the spinner, not the same error face again. `retry()` ignores a press
  while a request is already out; the checking face's own button greys out likewise.
- 🔴 **"ฉันโอนแล้ว"** exists on exactly two faces — payable and overdue (`paymentCanClaim`, A12-D3) — and nowhere
  else (not on rejected, review, not-configured, cancelled, 404/503, loading, checking). It is a plain press with no
  confirm dialog. The button's own state lives in `orderPaymentClaimViewModelProvider`, **not** in the page's answer
  (a reload mid-claim must not re-enable it). Outcomes (`OrderPaymentViewModel.claim()`): 200 → the claim's own answer
  is the page, no extra GET, and the orders tab is invalidated; 409 → reload and show what the order really is;
  404 → not-found face; 429 → the approved "คุณกดถี่เกินไป…"; network/5xx → "แจ้งโอนไม่สำเร็จ…" and press again
  (safe — the server answers a repeat with the same result, A12-D2). `claim()` and `submit()` hold `keepAlive` until
  they settle (and release it on success **and** failure — tested), so leaving the page mid-press still lands the
  answer. The orders tab is reloaded after every outcome except a 429 (200, 409, 404 and an unknown failure — the
  server may have taken the claim). A bare HTTP 429 with no error envelope is the claim's rate-limit too.
- **Rejected** (`CANCELLED` + `payment_status = REJECTED` — never `CANCELLED` alone): the A7-D7 badge, then
  `cancellation_reason` exactly as sent (no trim, no translation, nothing when blank), LINE, no button.
- 🔴 **Overdue is the server's word.** `paymentViewKindOf` reads `is_payment_overdue` and nothing else; the
  countdown (`remainingAtReceipt − stopwatch.elapsed`, both server clocks) only *displays*, and at zero it
  *asks again* — it never flips the page to "หมดเวลา". Only `build()` arms a timer (one `Timer` per rebuild, only
  while the screen is open, the app is `resumed` — `inactive` counts as not in front — and no request is in flight);
  `_ask()` arms nothing, because every ask moves the state loading → answer and so rebuilds. No `DateTime.now()`/own `Stopwatch(` in the feature except the
  one factory in `payment_providers.dart` (scan-enforced). No `Date` header → no clock row at all.
- 🔴 **Coming back to the app reloads, always** (`didChangeAppLifecycleState(resumed)`); the new answer carries a new
  stopwatch, which is the re-anchor.
- **Copy values are the API's strings**, never the drawn ones (`1111111111`, not `111-1-11111-1`; `1250.00`, not
  `฿1,250.00`). The amount is a decimal string end to end (`formatThbDecimal`).
- 404 `ORDER_NOT_FOUND` (not found *or* not yours — same answer, A7-D4), 503 `PAYMENT_DESTINATION_NOT_CONFIGURED`
  and `bank_transfer: null` on a payable order each have a face; every state the buyer cannot move on from alone
  ends with `OrdersSupportNotice` (LINE, copyable — AC-9). A 404/503 on a reload replaces a stale account on screen.
- The owner-approved sentences are `AppStrings.payment*Notice/Hint/Cta/RateLimited`, pinned verbatim by
  `payment_wording_test.dart` (the "checking" sentence was approved at GATE 2). The overdue sentence names the
  "ฉันโอนแล้ว" button, which that face now has. The one sentence not on the approved list is
  `paymentClaimFailed` ("แจ้งโอนไม่สำเร็จ กรุณาลองอีกครั้ง").
- Shared with `orders/` and moved to `core/` for this: `OrderStatusBadge`, `OrdersSupportNotice`, `CopyIconButton`
  (`core/widgets/`), `OrderDisplayStatus`/`OrderPaymentStatus` (`core/catalog/`), `formatCountdownMmSs`
  (`core/utils/`).
