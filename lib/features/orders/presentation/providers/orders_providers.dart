import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../data/datasources/orders_remote_data_source.dart';
import '../../data/repositories/orders_repository_impl.dart';
import '../../domain/repositories/orders_repository.dart';
import '../../domain/usecases/get_my_orders.dart';

final Provider<OrdersRemoteDataSource> ordersRemoteDataSourceProvider =
    Provider<OrdersRemoteDataSource>(
      (ref) => OrdersRemoteDataSourceImpl(ref.watch(dioProvider)),
    );

final Provider<OrdersRepository> ordersRepositoryProvider =
    Provider<OrdersRepository>(
      (ref) => OrdersRepositoryImpl(ref.watch(ordersRemoteDataSourceProvider)),
    );

final Provider<GetMyOrders> getMyOrdersProvider = Provider<GetMyOrders>(
  (ref) => GetMyOrders(ref.watch(ordersRepositoryProvider)),
);
