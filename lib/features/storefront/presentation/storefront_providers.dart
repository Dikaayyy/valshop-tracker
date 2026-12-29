import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/network/dio_factory.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/datasources/riot_store_remote_data_source.dart';
import '../data/datasources/valorant_api_data_source.dart';
import '../data/repositories/storefront_repository_impl.dart';
import '../domain/entities/storefront.dart';
import '../domain/repositories/storefront_repository.dart';

final riotDioProvider = Provider<Dio>((ref) {
  return DioFactory.createRiotDio();
});

final valorantApiDioProvider = Provider<Dio>((ref) {
  return DioFactory.createValorantApiDio();
});

final riotStoreRemoteDataSourceProvider = Provider<RiotStoreRemoteDataSource>(
  (ref) {
    return RiotStoreRemoteDataSource(
      dio: ref.watch(riotDioProvider),
    );
  },
);

final valorantApiDataSourceProvider = Provider<ValorantApiDataSource>((ref) {
  return ValorantApiDataSource(
    dio: ref.watch(valorantApiDioProvider),
  );
});

final storefrontRepositoryProvider = Provider<StorefrontRepository>((ref) {
  return StorefrontRepositoryImpl(
    secureStorage: ref.watch(secureTokenStorageProvider),
    sessionWiper: ref.watch(sessionWiperProvider),
    riotRemoteDataSource: ref.watch(riotStoreRemoteDataSourceProvider),
    valorantApiDataSource: ref.watch(valorantApiDataSourceProvider),
  );
});

class StorefrontController extends AsyncNotifier<Storefront> {
  @override
  Future<Storefront> build() {
    return _loadStorefront();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_loadStorefront);
  }

  Future<Storefront> _loadStorefront() async {
    try {
      return await ref.read(storefrontRepositoryProvider).fetchStorefront();
    } on SessionExpiredFailure {
      ref.read(authControllerProvider.notifier).markSessionExpired();
      rethrow;
    }
  }
}

final storefrontControllerProvider =
    AsyncNotifierProvider<StorefrontController, Storefront>(
  StorefrontController.new,
);
