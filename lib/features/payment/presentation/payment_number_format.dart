/// Display-only grouping for the numbers the buyer reads off the screen and
/// types into a banking app. The copy buttons never see these — they copy the
/// API's value (SCR-08 AC-2), so this can be wrong about a bank's layout
/// without ever sending anyone's money to a different account.
///
/// Only the two shapes whose grouping is common knowledge are touched; every
/// other length is returned exactly as given rather than guessed at.
library;

/// A 10-digit Thai bank account as `xxx-x-xxxxx-x`.
String formatAccountNumberForDisplay(String accountNo) {
  if (!RegExp(r'^\d{10}$').hasMatch(accountNo)) return accountNo;
  return '${accountNo.substring(0, 3)}-${accountNo.substring(3, 4)}-'
      '${accountNo.substring(4, 9)}-${accountNo.substring(9)}';
}

/// A 10-digit mobile PromptPay id as `xxx-xxx-xxxx`; the 15-digit reference
/// form is left alone.
String formatPromptPayForDisplay(String promptpayId) {
  if (!RegExp(r'^\d{10}$').hasMatch(promptpayId)) return promptpayId;
  return '${promptpayId.substring(0, 3)}-${promptpayId.substring(3, 6)}-'
      '${promptpayId.substring(6)}';
}
