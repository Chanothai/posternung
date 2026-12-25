import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../data/datasources/payment_remote_data_source.dart';
import '../../data/repositories/payment_repository_impl.dart';
import '../../domain/repositories/payment_repository.dart';
import '../../domain/usecases/claim_order_payment.dart';
import '../../domain/usecases/get_order_payment.dart';

final Provider<PaymentRemoteDataSource> paymentRemoteDataSourceProvider =
    Provider<PaymentRemoteDataSource>(
      (ref) => PaymentRemoteDataSourceImpl(ref.watch(dioProvider)),
    );

final Provider<PaymentRepository> paymentRepositoryProvider =
    Provider<PaymentRepository>(
      (ref) =>
          PaymentRepositoryImpl(ref.watch(paymentRemoteDataSourceProvider)),
    );

final Provider<GetOrderPayment> getOrderPaymentProvider =
    Provider<GetOrderPayment>(
      (ref) => GetOrderPayment(ref.watch(paymentRepositoryProvider)),
    );

final Provider<ClaimOrderPayment> claimOrderPaymentProvider =
    Provider<ClaimOrderPayment>(
      (ref) => ClaimOrderPayment(ref.watch(paymentRepositoryProvider)),
    );

/// Makes the `Stopwatch` each answer is anchored on. A provider only so a
/// test can hand in a stopwatch it controls: `flutter_test`'s fake clock
/// moves `Timer`s but not `Stopwatch.elapsed`
/// (`test/support/manual_stopwatch.dart`). Production never overrides it.
final Provider<Stopwatch Function()> paymentStopwatchFactoryProvider =
    Provider<Stopwatch Function()>(
      (ref) =>
          () => Stopwatch()..start(),
    );
