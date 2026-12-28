/// The shop's receiving account, as the server describes it right now
/// (`BankTransferDetails` — `ADR-0035` A11-D3).
///
/// 🔴 Every value is kept exactly as the API sent it — no trimming, no
/// grouping, no case change. What the buyer copies is this value; any
/// display formatting happens in the widget and never writes back here
/// (SCR-08 AC-2). Never persisted, never logged, never a constant
/// (`BUSINESS_RULES.md` BR-P11).
class BankTransferDetails {
  const BankTransferDetails({
    required this.bankName,
    required this.accountName,
    required this.accountNo,
    required this.promptpayId,
  });

  final String bankName;

  /// The account holder's name — not the platform's (A6-D4, SCR-08 AC-12).
  final String accountName;

  /// Digits only, no dashes or spaces (the contract's pattern).
  final String accountNo;

  /// `null` = the shop did not set one.
  final String? promptpayId;
}
