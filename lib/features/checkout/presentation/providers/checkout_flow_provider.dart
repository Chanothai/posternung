import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/session_provider.dart';
import '../../../poster/domain/entities/poster_detail.dart';
import '../../domain/entities/reservation.dart';

/// What `/checkout` needs to exist, held in the state layer rather than
/// handed to the route (`ADR-0018` Amendment 2 A2-D2 — same shape as
/// `OtpFlowState`/`EmailVerificationFlowState`).
///
/// Carries the [reservation] the buyer just made plus a [posterSnapshot] of
/// the listing SCR-05 already loaded, so the checkout screen never has to
/// issue its own `GET /posters/{id}` just to show a title/price/image.
/// 🔴 Deliberately carries **no shipping address field** (SCR-07 AC-2) — the
/// form's values live only in the screen's own `TextEditingController`s.
class CheckoutFlowState {
  /// [stopwatch] is a test-only seam — production call sites never pass it,
  /// so every real flow gets a genuine, already-running `Stopwatch`. Tests
  /// pass a fake (e.g. a `Stopwatch` subclass overriding `elapsed`) because
  /// `flutter_test`'s fake-async clock (`tester.pump(Duration)`) virtualizes
  /// `Timer`, but **not** `Stopwatch.elapsed` — that reads real wall-clock
  /// ticks regardless of which `Zone` it runs in, so a test that needs to
  /// advance the countdown deterministically has to control this value
  /// directly rather than relying on `tester.pump` to move it.
  CheckoutFlowState({
    required this.reservation,
    required this.posterSnapshot,
    Stopwatch? stopwatch,
  }) : stopwatch = stopwatch ?? (Stopwatch()..start());

  final Reservation reservation;
  final PosterDetail posterSnapshot;

  /// Started the instant this flow began — i.e. the moment the reservation
  /// response was received, not whenever `/checkout` happens to build.
  /// `reservationCountdownProvider` computes remaining time as
  /// `reservation.countdownSpan - stopwatch.elapsed`, anchored here rather
  /// than on repeated `DateTime.now()` reads (GATE 1 §6 item 5 — the same
  /// reasoning `StartupTrace` uses elsewhere in this app).
  final Stopwatch stopwatch;
}

/// Owns the checkout flow's state for as long as `/checkout` is open. Same
/// "start() overwrites wholesale, clear() only from the observer" shape as
/// `OtpFlowNotifier` — see that class's doc comment for why `clear()` must
/// be called from `CheckoutFlowObserver` (`didPop` **and** `didRemove`, the
/// latter for a `go()` that drops the page) and not from
/// `State.dispose()`/`GoRoute.onExit` (both also fire on a
/// `GoRouter.refresh()` that never left the route). The sign-out clears it
/// too (`ADR-0037` A7-D3).
///
/// 🔴 The reserve path (`ReserveListingViewModel.reserve`) must write
/// through [startIfOwnedBy], never [start] — see that method for why.
/// [start] stays as the unconditional write for callers that *know* no
/// other flow can be open (today: tests seeding a flow directly).
class CheckoutFlowNotifier extends Notifier<CheckoutFlowState?> {
  /// `/checkout` is on the navigator's stack right now (set by
  /// `CheckoutFlowObserver` on push, unset on pop/remove). Not part of the
  /// state: nothing renders from it, it only answers [startIfOwnedBy].
  bool _checkoutOpen = false;

  /// Started when a reserve response a mounted button is about to turn into
  /// `push(/checkout)` is written: the push follows in the same microtask
  /// chain, so for [_pushGap] the flow counts as "about to be in use". Ended
  /// by the observer's push; a `Stopwatch` rather than a `Timer` so nothing
  /// is left pending when the buyer never pushes (button unmounted).
  Stopwatch? _navigationPendingSince;

  /// Far longer than the microtask hop it bridges, far shorter than anything
  /// a person does.
  static const Duration _pushGap = Duration(seconds: 1);

  bool get _navigationPending {
    final Stopwatch? since = _navigationPendingSince;
    return since != null && since.elapsed < _pushGap;
  }

  @override
  CheckoutFlowState? build() {
    // ADR-0037 A7-D3 — a flow holds one buyer's reservation and poster
    // snapshot; it must not survive the sign-out (the provider is keepAlive,
    // see `test/core/riverpod_lifetime_test.dart`).
    ref.listen(sessionProvider, (previous, next) {
      if (previous?.value != null && next.value == null) clear();
    });
    return null;
  }

  void start(CheckoutFlowState flow) => state = flow;

  /// The `/checkout` route was pushed (called by `CheckoutFlowObserver`).
  void markCheckoutOpened() {
    _checkoutOpen = true;
    _navigationPendingSince = null;
  }

  /// The `/checkout` route left the stack by pop or remove — synchronously,
  /// unlike the deferred [clear] the observer schedules next to it.
  void markCheckoutClosed() => _checkoutOpen = false;

  /// Offers [flow] as the open flow. Returns whether it was taken.
  ///
  /// This is the single gate for reserve responses, and it **reconciles
  /// rather than overwrites** (code-critic 2026-09-17, F-High): since
  /// `ADR-0037` A5-D2 the reserve response is handed to this notifier even
  /// after the buyer has left the poster's screen, so a late 201 for A could
  /// replace the flow of B while `/checkout` shows B's snapshot, and
  /// `CheckoutViewModel.submit()` (which reads `reservation.id` from here)
  /// would `POST /orders` for A. Dropping A's response loses nothing: the
  /// server still holds A's reservation and A5-D1 replays it as 200.
  ///
  /// 🔴 A flow of **another** poster blocks the offer only while it is
  /// actually in use (`ADR-0037` A7-D1): its `/checkout` is on the stack, or a
  /// mounted button has just written it and is about to push. A flow nobody
  /// ever opened (the buyer left poster A before the answer came) is replaced
  /// — otherwise it silently swallows every later "ซื้อเลย" on another poster.
  ///
  /// [navigating] is `true` only when the caller will push `/checkout`
  /// straight after this call.
  ///
  /// The decision lives here — not in the view model — so there is exactly
  /// one place that can answer "may this response become the open flow?".
  bool startIfOwnedBy(
    String posterId,
    CheckoutFlowState flow, {
    bool navigating = false,
  }) {
    final CheckoutFlowState? current = state;
    if (current != null &&
        current.reservation.posterId != posterId &&
        (_checkoutOpen || _navigationPending)) {
      return false;
    }
    state = flow;
    _navigationPendingSince = navigating ? (Stopwatch()..start()) : null;
    return true;
  }

  void clear() {
    _navigationPendingSince = null;
    state = null;
  }
}

final NotifierProvider<CheckoutFlowNotifier, CheckoutFlowState?>
checkoutFlowProvider =
    NotifierProvider<CheckoutFlowNotifier, CheckoutFlowState?>(
      CheckoutFlowNotifier.new,
    );
