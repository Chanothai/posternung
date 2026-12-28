/// Status of the order's latest `payments` row (`PaymentStatus` in
/// `docs/api/openapi.yaml`). Pure Dart — no Flutter, no `data/` import.
enum OrderPaymentStatus { awaiting, claimed, verified, rejected }

/// `null` for anything this build doesn't know (and for a wire `null`, which
/// means "no payment reported yet") — an unknown value must degrade to the
/// neutral badge, never crash the list (same convention as
/// `orderStatusFromApi`).
OrderPaymentStatus? orderPaymentStatusFromApi(String? value) => switch (value) {
  'AWAITING' => OrderPaymentStatus.awaiting,
  'CLAIMED' => OrderPaymentStatus.claimed,
  'VERIFIED' => OrderPaymentStatus.verified,
  'REJECTED' => OrderPaymentStatus.rejected,
  _ => null,
};
