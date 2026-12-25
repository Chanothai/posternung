import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/bank_transfer_details.dart';

part 'bank_transfer_model.freezed.dart';
part 'bank_transfer_model.g.dart';

/// DTO for `BankTransferDetails`. Checked field by field against
/// `docs/api/openapi.yaml`: all four are `required`; `bank_name`,
/// `account_name` and `account_no` are non-null strings, `promptpay_id` is
/// `string | null`. `account_no` stays a `String` — digits-only on the wire,
/// but an identifier, never a number (a leading zero is data).
@freezed
abstract class BankTransferModel with _$BankTransferModel {
  const BankTransferModel._();

  const factory BankTransferModel({
    @JsonKey(name: 'bank_name') required String bankName,
    @JsonKey(name: 'account_name') required String accountName,
    @JsonKey(name: 'account_no') required String accountNo,
    @JsonKey(name: 'promptpay_id') required String? promptpayId,
  }) = _BankTransferModel;

  factory BankTransferModel.fromJson(Map<String, dynamic> json) =>
      _$BankTransferModelFromJson(json);

  BankTransferDetails toEntity() => BankTransferDetails(
    bankName: bankName,
    accountName: accountName,
    accountNo: accountNo,
    promptpayId: promptpayId,
  );
}
