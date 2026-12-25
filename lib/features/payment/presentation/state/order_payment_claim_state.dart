/// Why the last "ฉันโอนแล้ว" press did not go through and may be pressed
/// again.
enum PaymentClaimFailure {
  /// 429 — the server said the buyer is pressing too often.
  rateLimited,

  /// Network down, a 5xx, or anything else that left the outcome unknown.
  /// Pressing again is safe: the server answers a repeat with the same
  /// result (`ADR-0035` A12-D2).
  failed,
}

/// Where the claim button is. Its own state, not part of the page's answer:
/// a reload that lands while the claim is in flight must not re-enable the
/// button.
sealed class PaymentClaimState {
  const PaymentClaimState();
}

class PaymentClaimIdle extends PaymentClaimState {
  const PaymentClaimIdle();
}

/// "กำลังแจ้ง" — the button cannot be pressed again.
class PaymentClaimSubmitting extends PaymentClaimState {
  const PaymentClaimSubmitting();
}

class PaymentClaimFailed extends PaymentClaimState {
  const PaymentClaimFailed(this.failure);

  final PaymentClaimFailure failure;
}
