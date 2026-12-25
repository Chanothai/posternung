import 'package:posternung/core/catalog/order_payment_status.dart';
import 'package:posternung/core/catalog/order_status.dart';
import 'package:posternung/features/payment/domain/entities/bank_transfer_details.dart';
import 'package:posternung/features/payment/domain/entities/order_payment.dart';

/// Obviously fake on purpose (this repo may be public — `ADR-0035` A11-D8):
/// every number is one digit repeated, every name says it is a test value.
/// Two complete sets, so a test can prove the screen shows whichever one the
/// API returned and not a constant (SCR-08 AC-11).
const BankTransferDetails bankSetA = BankTransferDetails(
  bankName: 'ธนาคารทดสอบ เอ',
  accountName: 'ชื่อบัญชีปลอม เอ',
  accountNo: '1111111111',
  promptpayId: '0000000000',
);

const BankTransferDetails bankSetB = BankTransferDetails(
  bankName: 'ธนาคารทดสอบ บี',
  accountName: 'ชื่อบัญชีปลอม บี',
  accountNo: '2222222222',
  promptpayId: null,
);

/// The shape the API sends for a bank account — all four keys, always.
Map<String, dynamic> bankTransferJson([BankTransferDetails bank = bankSetA]) =>
    {
      'bank_name': bank.bankName,
      'account_name': bank.accountName,
      'account_no': bank.accountNo,
      'promptpay_id': bank.promptpayId,
    };

/// A full `OrderPaymentResponse` — exactly the contract's nine keys.
Map<String, dynamic> orderPaymentJson({
  String status = 'AWAITING_PAYMENT',
  bool isPaymentOverdue = false,
  Object? bankTransfer = _useSetA,
  String? paymentDueAt = '2026-12-25T13:00:00Z',
  String? paymentStatus,
  String? cancellationReason,
}) => {
  'order_id': '11111111-1111-1111-1111-111111111111',
  'order_no': 'PN-261225-0001',
  'status': status,
  'total_amount': '1250.00',
  'payment_due_at': paymentDueAt,
  'is_payment_overdue': isPaymentOverdue,
  'payment_status': paymentStatus,
  'cancellation_reason': cancellationReason,
  'bank_transfer': identical(bankTransfer, _useSetA)
      ? bankTransferJson()
      : bankTransfer,
};

const Object _useSetA = Object();

/// The instant the fixture's server "answered". 30 minutes before
/// [fixtureDueAt], so a default pending order has 30:00 on the clock.
final DateTime fixtureServerNow = DateTime.utc(2026, 12, 25, 12, 30);
final DateTime fixtureDueAt = DateTime.utc(2026, 12, 25, 13);

/// An `OrderPayment`; defaults describe a payable order with set A and
/// 30 minutes left by the server's own two clocks.
OrderPayment orderPaymentFixture({
  OrderStatus? status = OrderStatus.awaitingPayment,
  String totalAmount = '1250.00',
  bool isPaymentOverdue = false,
  OrderPaymentStatus? paymentStatus,
  String? cancellationReason,
  BankTransferDetails? bankTransfer = bankSetA,
  DateTime? paymentDueAt,
  DateTime? serverReceivedAt,
  String orderNo = 'PN-261225-0001',
  bool noDueAt = false,
  bool noServerNow = false,
}) => OrderPayment(
  orderId: '11111111-1111-1111-1111-111111111111',
  orderNo: orderNo,
  status: status,
  totalAmount: totalAmount,
  paymentDueAt: noDueAt ? null : (paymentDueAt ?? fixtureDueAt),
  isPaymentOverdue: isPaymentOverdue,
  paymentStatus: paymentStatus,
  cancellationReason: cancellationReason,
  bankTransfer: bankTransfer,
  serverReceivedAt: noServerNow ? null : (serverReceivedAt ?? fixtureServerNow),
);

/// What the claim endpoint answers on 200: under review, `CLAIMED`, and no
/// account any more (`bank_transfer` is null off `AWAITING_PAYMENT` — A11-D4).
OrderPayment claimedFixture({DateTime? serverReceivedAt}) =>
    orderPaymentFixture(
      status: OrderStatus.paymentReview,
      paymentStatus: OrderPaymentStatus.claimed,
      bankTransfer: null,
      serverReceivedAt: serverReceivedAt,
    );
