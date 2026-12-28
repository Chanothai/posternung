// SCR-08 — the DTO against `OrderPaymentResponse` / `BankTransferDetails`
// (docs/api/openapi.yaml), field by field: all nine keys, and no tenth.

import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/catalog/order_payment_status.dart';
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
    expect(entity.paymentStatus, isNull);
    expect(entity.cancellationReason, isNull);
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

  test('payment_status and cancellation_reason (A12-D4) land in the entity '
      'with their own types; the reason is kept exactly as sent', () {
    final e = OrderPaymentModel.fromJson(
      orderPaymentJson(
        status: 'CANCELLED',
        bankTransfer: null,
        paymentStatus: 'REJECTED',
        cancellationReason: '  ยอดโอนไม่ตรง\nโปรดโอนใหม่  ',
      ),
    ).toEntity();
    expect(e.status, OrderStatus.cancelled);
    expect(e.paymentStatus, OrderPaymentStatus.rejected);
    expect(e.cancellationReason, '  ยอดโอนไม่ตรง\nโปรดโอนใหม่  ');
  });

  test('every PaymentStatus value of the contract is read', () {
    for (final entry in {
      'AWAITING': OrderPaymentStatus.awaiting,
      'CLAIMED': OrderPaymentStatus.claimed,
      'VERIFIED': OrderPaymentStatus.verified,
      'REJECTED': OrderPaymentStatus.rejected,
    }.entries) {
      expect(
        OrderPaymentModel.fromJson(
          orderPaymentJson(paymentStatus: entry.key),
        ).toEntity().paymentStatus,
        entry.value,
        reason: entry.key,
      );
    }
  });

  test('a payment_status this build does not know degrades to null, it does '
      'not throw — and a wire null is "never claimed"', () {
    expect(
      OrderPaymentModel.fromJson(
        orderPaymentJson(paymentStatus: 'REFUNDED'),
      ).toEntity().paymentStatus,
      isNull,
    );
    expect(
      OrderPaymentModel.fromJson(orderPaymentJson()).toEntity().paymentStatus,
      isNull,
    );
  });

  test('payment_status must be a string when present — a number is a contract '
      'violation, not a value', () {
    final json = orderPaymentJson()..['payment_status'] = 1;
    expect(() => OrderPaymentModel.fromJson(json), throwsA(isA<TypeError>()));
  });

  test('the DTO reads no field the contract lacks: its wire keys are exactly '
      'the contract\'s nine', () {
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
      'payment_status',
      'cancellation_reason',
      'bank_transfer',
    });
  });
}
