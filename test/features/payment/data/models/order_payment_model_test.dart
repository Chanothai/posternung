// SCR-08 — the DTO against `OrderPaymentResponse` / `BankTransferDetails`
// (docs/api/openapi.yaml), field by field, including the keys the DTO must
// NOT carry yet.

import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/features/payment/data/models/order_payment_model.dart';

import '../../../../support/payment_fixtures.dart';

void main() {
  test('every contract field lands in the entity with its own type', () {
    final entity = OrderPaymentModel.fromJson(orderPaymentJson()).toEntity();

    expect(entity.orderId, '11111111-1111-1111-1111-111111111111');
    expect(entity.orderNo, 'PN-261225-0001');
    expect(entity.status, OrderStatus.awaitingPayment);
    expect(entity.totalAmount, '1250.00');
    expect(entity.totalAmount, isA<String>());
    expect(entity.paymentDueAt, DateTime.utc(2026, 12, 25, 13));
    expect(entity.isPaymentOverdue, isFalse);
    final bank = entity.bankTransfer!;
    expect(bank.bankName, bankSetA.bankName);
    expect(bank.accountName, bankSetA.accountName);
    expect(bank.accountNo, '1111111111');
    expect(bank.promptpayId, '0000000000');
  });

  test('total_amount is a decimal STRING on the wire — a JSON number is a '
      'contract violation this DTO refuses instead of rounding (SCR-05 '
      'price lesson)', () {
    final json = orderPaymentJson()..['total_amount'] = 1250.0;
    expect(() => OrderPaymentModel.fromJson(json), throwsA(isA<TypeError>()));
  });

  test('account_no keeps its leading zero — it is an identifier, not a '
      'number', () {
    final json = orderPaymentJson(
      bankTransfer: {...bankTransferJson(), 'account_no': '0123456789'},
    );
    expect(
      OrderPaymentModel.fromJson(json).toEntity().bankTransfer!.accountNo,
      '0123456789',
    );
  });

  test('bank_transfer null and promptpay_id null are both real answers', () {
    final noBank = OrderPaymentModel.fromJson(
      orderPaymentJson(bankTransfer: null, isPaymentOverdue: true),
    ).toEntity();
    expect(noBank.bankTransfer, isNull);
    expect(noBank.isPaymentOverdue, isTrue);

    final noPromptPay = OrderPaymentModel.fromJson(
      orderPaymentJson(bankTransfer: bankTransferJson(bankSetB)),
    ).toEntity();
    expect(noPromptPay.bankTransfer!.promptpayId, isNull);
  });

  test('payment_due_at null is allowed', () {
    final e = OrderPaymentModel.fromJson(
      orderPaymentJson(paymentDueAt: null),
    ).toEntity();
    expect(e.paymentDueAt, isNull);
  });

  test('an unknown status degrades to null, it does not throw', () {
    final e = OrderPaymentModel.fromJson(
      orderPaymentJson(status: 'SOMETHING_NEW'),
    ).toEntity();
    expect(e.status, isNull);
  });

  test('a missing required key fails loudly — the DTO does not default it', () {
    for (final key in [
      'order_id',
      'order_no',
      'status',
      'total_amount',
      'is_payment_overdue',
    ]) {
      final json = orderPaymentJson()..remove(key);
      expect(
        () => OrderPaymentModel.fromJson(json),
        throwsA(isA<TypeError>()),
        reason: 'dropping $key should not parse',
      );
    }
  });

  test('keys the contract does not have yet (payment_status, '
      'cancellation_reason — A12-D4, GATE 2) are ignored, not required', () {
    final json = orderPaymentJson()
      ..['payment_status'] = 'CLAIMED'
      ..['cancellation_reason'] = 'x';
    expect(() => OrderPaymentModel.fromJson(json), returnsNormally);
  });

  test('the DTO reads no field the contract lacks: its wire keys are exactly '
      'the contract\'s seven', () {
    // `toJson` is generated from the same annotations as `fromJson`; its key
    // set is therefore the set of wire names the DTO knows.
    final keys = OrderPaymentModel.fromJson(orderPaymentJson()).toJson().keys;
    expect(keys.toSet(), {
      'order_id',
      'order_no',
      'status',
      'total_amount',
      'payment_due_at',
      'is_payment_overdue',
      'bank_transfer',
    });
  });
}
