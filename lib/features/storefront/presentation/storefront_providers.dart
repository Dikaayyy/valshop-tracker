import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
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

final riotStoreRemoteDataSourceProvider = Provider<RiotStoreRemoteDataSource>((
  ref,
) {
  return RiotStoreRemoteDataSource(dio: ref.watch(riotDioProvider));
});

final valorantApiDataSourceProvider = Provider<ValorantApiDataSource>((ref) {
  return ValorantApiDataSource(dio: ref.watch(valorantApiDioProvider));
});

final debugDummyNightMarketProvider = Provider<bool>((ref) => false);

final storefrontRepositoryProvider = Provider<StorefrontRepository>((ref) {
  return StorefrontRepositoryImpl(
    secureStorage: ref.watch(secureTokenStorageProvider),
    sessionWiper: ref.watch(sessionWiperProvider),
    riotRemoteDataSource: ref.watch(riotStoreRemoteDataSourceProvider),
    valorantApiDataSource: ref.watch(valorantApiDataSourceProvider),
  );
});

class StorefrontController extends AsyncNotifier<Storefront> {
  int _requestId = 0;

  @override
  Future<Storefront> build() async {
    final requestId = ++_requestId;

    ref.listen<AsyncValue<AuthStatus>>(authControllerProvider, (
      previous,
      next,
    ) {
      if (next.isLoading) {
        _requestId++;
        return;
      }

      final status = next.value;
      if (status == AuthStatus.unauthenticated) {
        _requestId++;
        if (ref.mounted) {
          ref.invalidateSelf(asReload: false);
        }
      } else if (status == AuthStatus.sessionExpired) {
        _requestId++;
      } else if (previous?.value != AuthStatus.authenticated &&
          status == AuthStatus.authenticated) {
        if (ref.mounted) {
          ref.invalidateSelf(asReload: false);
        }
      }
    });

    if (ref.read(authControllerProvider).value != AuthStatus.authenticated) {
      return Completer<Storefront>().future;
    }

    try {
      return await _loadStorefront(requestId);
    } on RequestCancelledFailure {
      return Completer<Storefront>().future;
    }
  }

  Future<void> refresh() async {
    if (ref.read(authControllerProvider).value != AuthStatus.authenticated) {
      return;
    }

    final requestId = ++_requestId;
    state = const AsyncLoading();
    try {
      final data = await _loadStorefront(requestId);
      if (!_canEmit(requestId)) {
        return;
      }
      state = AsyncData(data);
    } on RequestCancelledFailure {
      return;
    } catch (error, stackTrace) {
      if (!_canEmit(requestId)) {
        return;
      }
      state = AsyncError(error, stackTrace);
    }
  }

  bool _canEmit(int requestId) {
    if (!ref.mounted || requestId != _requestId) {
      return false;
    }
    return ref.read(authControllerProvider).value == AuthStatus.authenticated;
  }

  Future<Storefront> _loadStorefront(int requestId) async {
    final keepAliveLink = ref.keepAlive();
    try {
      final result = await ref
          .read(storefrontRepositoryProvider)
          .fetchStorefront();
      if (!_canEmit(requestId)) {
        throw const RequestCancelledFailure();
      }
      if (kDebugMode &&
          ref.read(debugDummyNightMarketProvider) &&
          result.nightMarket == null) {
        return Storefront(
          dailyOffers: result.dailyOffers,
          dailyRemainingDurationInSeconds:
              result.dailyRemainingDurationInSeconds,
          fetchedAt: result.fetchedAt,
          nightMarket: _buildDebugDummyNightMarket(result.dailyOffers),
        );
      }
      return result;
    } on SessionExpiredFailure {
      if (_canEmit(requestId)) {
        ref.read(authControllerProvider.notifier).markSessionExpired();
      }
      rethrow;
    } finally {
      keepAliveLink.close();
    }
  }
}

final storefrontControllerProvider =
    AsyncNotifierProvider.autoDispose<StorefrontController, Storefront>(
      StorefrontController.new,
    );

NightMarket _buildDebugDummyNightMarket(List<StoreSkinItem> dailyOffers) {
  String? iconAt(int index) => dailyOffers.isEmpty
      ? null
      : dailyOffers[index % dailyOffers.length].displayIcon;

  return NightMarket(
    remainingDurationInSeconds: 6 * 86400 + 5 * 3600 + 42 * 60 + 19,
    offers: <StoreSkinItem>[
      StoreSkinItem(
        uuid: 'dummy-nm-1',
        displayName: 'Prime Vandal (Dummy)',
        displayIcon: iconAt(0),
        priceVp: 1775,
        discountedPriceVp: 1154,
        discountPercent: 35,
        tier: const SkinTierInfo(
          displayName: 'Premium Edition',
          highlightColorHex: '#D1548D',
        ),
        isSeen: false,
      ),
      StoreSkinItem(
        uuid: 'dummy-nm-2',
        displayName: 'Reaver Operator (Dummy)',
        displayIcon: iconAt(1),
        priceVp: 1775,
        discountedPriceVp: 1065,
        discountPercent: 40,
        tier: const SkinTierInfo(
          displayName: 'Exclusive Edition',
          highlightColorHex: '#F5955B',
        ),
        isSeen: false,
      ),
      StoreSkinItem(
        uuid: 'dummy-nm-3',
        displayName: 'Smite Knife Tanpa Harga (Dummy)',
        displayIcon: iconAt(2),
        tier: const SkinTierInfo(
          displayName: 'Deluxe Edition',
          highlightColorHex: '#009587',
        ),
        isSeen: false,
      ),
      StoreSkinItem(
        uuid: 'dummy-nm-4',
        displayName: 'Oni Phantom (Dummy)',
        displayIcon: iconAt(3),
        priceVp: 1775,
        discountedPriceVp: 994,
        discountPercent: 44,
        tier: const SkinTierInfo(
          displayName: 'Premium Edition',
          highlightColorHex: '#D1548D',
        ),
        isSeen: false,
      ),
      StoreSkinItem(
        uuid: 'dummy-nm-5',
        displayName: 'Ion Sheriff (Dummy)',
        displayIcon: iconAt(0),
        priceVp: 1775,
        discountedPriceVp: 1243,
        discountPercent: 30,
        tier: const SkinTierInfo(
          displayName: 'Select Edition',
          highlightColorHex: '#5A9FE2',
        ),
        isSeen: false,
      ),
      StoreSkinItem(
        uuid: 'dummy-nm-6',
        displayName: 'Forsaken Classic (Dummy)',
        displayIcon: iconAt(1),
        priceVp: 1775,
        discountedPriceVp: 905,
        discountPercent: 49,
        tier: const SkinTierInfo(
          displayName: 'Premium Edition',
          highlightColorHex: '#D1548D',
        ),
        isSeen: false,
      ),
    ],
  );
}
