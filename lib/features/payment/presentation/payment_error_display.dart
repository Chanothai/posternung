import '../../../core/error/order_exception.dart';

// The words for any *other* failed load come from `orders_error_display.dart`'s
// `ordersErrorMessageFor` — the same allowlist table (transport codes → this
// app's Thai, then the backend's own `displayMessage`, then the static
// fallback), reused rather than copied so ADR-0017 D9's "one mapper per
// feature" count (`error_message_safety_test.dart`) does not grow for a table
// that would be identical. It never reads `details` (SCR-08 AC-8).

/// Backend `error_code` for "no such order, or not yours" — the two cases
/// answer identically on purpose (`ADR-0035` A7-D4), so the page does too.
const String orderNotFoundCode = 'ORDER_NOT_FOUND';

/// "The shop has not set a receiving account" (`ADR-0035` A11-D5).
const String paymentDestinationNotConfiguredCode =
    'PAYMENT_DESTINATION_NOT_CONFIGURED';

bool isOrderNotFound(Object? error) =>
    error is OrderException && error.code == orderNotFoundCode;

bool isPaymentDestinationNotConfigured(Object? error) =>
    error is OrderException &&
    error.code == paymentDestinationNotConfiguredCode;

/// The claim was refused because it came too often (429, per user —
/// `ADR-0035` A12-D5).
const String paymentClaimRateLimitedCode = 'PAYMENT_CLAIM_RATE_LIMITED';

/// The order is not in a state a claim can move (409) — cancelled, verified,
/// … — so what the buyer sees must come from a fresh read, not from this
/// answer.
const String orderTransitionNotAllowedCode = 'ORDER_TRANSITION_NOT_ALLOWED';

bool isPaymentClaimRateLimited(Object? error) =>
    error is OrderException && error.code == paymentClaimRateLimitedCode;

bool isOrderTransitionNotAllowed(Object? error) =>
    error is OrderException && error.code == orderTransitionNotAllowedCode;
