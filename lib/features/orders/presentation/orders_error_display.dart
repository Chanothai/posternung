import '../../../core/error/error_display.dart';
import '../../../core/error/order_exception.dart';
import '../../../core/strings/app_strings.dart';

/// Allowlist mapping (ADR-0017 D4/D9) for a failed `GET /orders`: transport
/// codes get this app's Thai, then the backend's own Thai `displayMessage`,
/// then [AppStrings.ordersErrorBody]. Anything that isn't an
/// [OrderException] gets the fallback.
String ordersErrorMessageFor(Object? error) => switch (error) {
  OrderException e => resolveErrorDisplay(
    e.displayMessage,
    code: e.code,
    codeMessages: const {
      'network_error': AppStrings.authErrorNetwork,
      'server_error': AppStrings.authErrorServer,
    },
    fallback: AppStrings.ordersErrorBody,
  ).message,
  _ => AppStrings.ordersErrorBody,
};
