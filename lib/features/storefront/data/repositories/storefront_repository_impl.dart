import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../../core/constants/riot_constants.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/storage/secure_token_storage.dart';
import '../../../../core/storage/session_wiper.dart';
import '../../domain/entities/storefront.dart';
import '../../domain/repositories/storefront_repository.dart';
import '../datasources/riot_store_remote_data_source.dart';
import '../datasources/valorant_api_data_source.dart';
import '../models/skin_level_dto.dart';
import '../models/storefront_dto.dart';

class _StagedException implements Exception {
  const _StagedException(this.stage, this.cause);

  final StorefrontFailureStage stage;
  final Object cause;
}

class StorefrontRepositoryImpl implements StorefrontRepository {
  StorefrontRepositoryImpl({
    required this._secureStorage,
    required this._sessionWiper,
    required this._riotRemoteDataSource,
    required this._valorantApiDataSource,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static final RegExp _safeErrorCodePattern = RegExp(r'^[A-Za-z0-9_.-]{1,64}$');

  final SecureTokenStorage _secureStorage;
  final SessionWiper _sessionWiper;
  final RiotStoreRemoteDataSource _riotRemoteDataSource;
  final ValorantApiDataSource _valorantApiDataSource;
  final DateTime Function() _clock;

  @override
  Future<Storefront> fetchStorefront() async {
    final startEpoch = _sessionWiper.wipeEpoch;
    final accessToken = await _secureStorage.readAccessToken();
    if (_sessionWiper.wipeEpoch != startEpoch) {
      throw const RequestCancelledFailure();
    }
    if (accessToken == null || accessToken.trim().isEmpty) {
      await _sessionWiper.wipeSession();
      throw const SessionExpiredFailure();
    }

    try {
      final initialResults = await Future.wait<String>(<Future<String>>[
        _runStage(
          StorefrontFailureStage.entitlements,
          () => _riotRemoteDataSource.fetchEntitlementsToken(accessToken),
        ),
        _runStage(
          StorefrontFailureStage.userinfo,
          () => _riotRemoteDataSource.fetchPuuid(accessToken),
        ),
        _runStage(
          StorefrontFailureStage.version,
          _valorantApiDataSource.fetchRiotClientVersion,
        ),
      ]);

      final entitlementsToken = initialResults[0];
      final puuid = initialResults[1];
      final riotClientVersion = initialResults[2];

      if (!await _isFetchStillValid(startEpoch, accessToken)) {
        throw const RequestCancelledFailure();
      }
      if (_sessionWiper.wipeEpoch != startEpoch) {
        throw const RequestCancelledFailure();
      }

      await Future.wait<void>(<Future<void>>[
        _secureStorage.writeEntitlementsToken(entitlementsToken),
        _secureStorage.writePuuid(puuid),
      ]);

      if (!await _isFetchStillValid(startEpoch, accessToken)) {
        throw const RequestCancelledFailure();
      }

      final storefrontDto = await _runStage(
        StorefrontFailureStage.storefront,
        () => _riotRemoteDataSource.fetchStorefront(
          puuid: puuid,
          accessToken: accessToken,
          entitlementsToken: entitlementsToken,
          riotClientVersion: riotClientVersion,
        ),
      );
      final fetchedAt = _clock();

      if (!await _isFetchStillValid(startEpoch, accessToken)) {
        throw const RequestCancelledFailure();
      }

      final catalogFuture = _runStage(
        StorefrontFailureStage.catalog,
        () => _valorantApiDataSource.getSkinCatalog(riotClientVersion),
      );
      final tierMapFuture =
          _valorantApiDataSource.getSkinTierMap(riotClientVersion);
      final catalog = await catalogFuture;
      final tierMap = await tierMapFuture;

      if (!await _isFetchStillValid(startEpoch, accessToken)) {
        throw const RequestCancelledFailure();
      }

      return _mapToEntity(
        dto: storefrontDto,
        catalog: catalog,
        tierMap: tierMap,
        fetchedAt: fetchedAt,
      );
    } on _StagedException catch (staged) {
      if (!await _isFetchStillValid(startEpoch, accessToken)) {
        throw const RequestCancelledFailure();
      }
      final cause = staged.cause;
      if (cause is DioException) {
        throw await _handleDioException(
          cause,
          stage: staged.stage,
          startEpoch: startEpoch,
          accessToken: accessToken,
        );
      }
      if (cause is FormatException) {
        throw DataParsingFailure('Gagal memproses data toko.', staged.stage);
      }
      if (cause is AppFailure) {
        throw cause;
      }
      throw UnexpectedFailure('Terjadi kesalahan tak terduga.', staged.stage);
    } on AppFailure {
      rethrow;
    } on Object {
      throw const UnexpectedFailure();
    }
  }

  Future<T> _runStage<T>(
    StorefrontFailureStage stage,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
    } on Object catch (error) {
      throw _StagedException(stage, error);
    }
  }

  Future<bool> _isFetchStillValid(
    int startEpoch,
    String startedAccessToken,
  ) async {
    if (_sessionWiper.wipeEpoch != startEpoch) {
      return false;
    }
    final currentToken = await _secureStorage.readAccessToken();
    if (_sessionWiper.wipeEpoch != startEpoch) {
      return false;
    }
    return currentToken != null && currentToken == startedAccessToken;
  }

  Storefront _mapToEntity({
    required StorefrontDto dto,
    required Map<String, SkinLevelDto> catalog,
    required Map<String, SkinTierInfo> tierMap,
    required DateTime fetchedAt,
  }) {
    final dailyOffers = dto.dailyOfferUuids
        .map(
          (uuid) => _resolveSkin(
            uuid,
            catalog,
            tierMap: tierMap,
            priceVp: dto.dailyOfferPricesVp[uuid.toLowerCase()],
          ),
        )
        .toList(growable: false);

    final bonusStore = dto.bonusStore;
    final NightMarket? nightMarket = bonusStore == null
        ? null
        : NightMarket(
            offers: bonusStore.offerDetails.isNotEmpty
                ? bonusStore.offerDetails
                    .map(
                      (detail) => _resolveSkin(
                        detail.uuid,
                        catalog,
                        tierMap: tierMap,
                        priceVp: detail.priceVp,
                        discountedPriceVp: detail.discountedPriceVp,
                        discountPercent: detail.discountPercent,
                        isSeen: detail.isSeen,
                      ),
                    )
                    .toList(growable: false)
                : bonusStore.offerUuids
                    .map(
                      (uuid) => _resolveSkin(
                        uuid,
                        catalog,
                        tierMap: tierMap,
                        isSeen: false,
                      ),
                    )
                    .toList(growable: false),
            remainingDurationInSeconds: bonusStore.remainingDurationInSeconds,
          );

    return Storefront(
      dailyOffers: List<StoreSkinItem>.unmodifiable(dailyOffers),
      dailyRemainingDurationInSeconds: dto.dailyRemainingDurationInSeconds,
      fetchedAt: fetchedAt,
      nightMarket: nightMarket,
    );
  }

  StoreSkinItem _resolveSkin(
    String uuid,
    Map<String, SkinLevelDto> catalog, {
    required Map<String, SkinTierInfo> tierMap,
    int? priceVp,
    int? discountedPriceVp,
    int? discountPercent,
    bool isSeen = true,
  }) {
    final key = uuid.toLowerCase();
    final matched = catalog[key];
    final tier = tierMap[key];
    if (matched == null) {
      return StoreSkinItem(
        uuid: uuid,
        displayName: unknownSkinDisplayName,
        priceVp: priceVp,
        discountedPriceVp: discountedPriceVp,
        discountPercent: discountPercent,
        tier: tier,
        isSeen: isSeen,
      );
    }

    return StoreSkinItem(
      uuid: uuid,
      displayName: matched.displayName,
      displayIcon: matched.displayIcon,
      priceVp: priceVp,
      discountedPriceVp: discountedPriceVp,
      discountPercent: discountPercent,
      tier: tier,
      isSeen: isSeen,
    );
  }

  Future<AppFailure> _handleDioException(
    DioException error, {
    required StorefrontFailureStage stage,
    required int startEpoch,
    required String accessToken,
  }) async {
    final statusCode = error.response?.statusCode;
    final errorCode = _extractSafeErrorCode(error.response?.data);

    if (_shouldWipeSession(error, errorCode: errorCode)) {
      if (!await _isFetchStillValid(startEpoch, accessToken)) {
        return const RequestCancelledFailure();
      }
      await _sessionWiper.wipeSession();
      return SessionExpiredFailure(
        'Sesi berakhir. Silakan login ulang.',
        stage,
        statusCode,
        errorCode,
      );
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return NetworkFailure(
          'Gangguan jaringan. Periksa koneksi internet Anda.',
          stage,
        );
      case DioExceptionType.badCertificate:
        return NetworkFailure(
          'Koneksi aman gagal diverifikasi.',
          stage,
        );
      case DioExceptionType.badResponse:
        if (statusCode != null && statusCode >= 500) {
          return ServerFailure(
            stage: stage,
            statusCode: statusCode,
            errorCode: errorCode,
          );
        }
        return ServerFailure(
          stage: stage,
          statusCode: statusCode,
          errorCode: errorCode,
          message: 'Permintaan gagal diproses. Coba lagi.',
        );
      case DioExceptionType.cancel:
      case DioExceptionType.unknown:
        return NetworkFailure(
          'Gangguan jaringan. Periksa koneksi internet Anda.',
          stage,
        );
    }
  }

  bool _shouldWipeSession(
    DioException error, {
    required String? errorCode,
  }) {
    final statusCode = error.response?.statusCode;
    if (statusCode == null) {
      return false;
    }

    final host = error.requestOptions.uri.host.toLowerCase();
    if (!_isExactRiotSessionHost(host)) {
      return false;
    }

    if (statusCode == 401 || statusCode == 403) {
      return true;
    }

    if (statusCode == 400 && host == RiotConstants.pdHost) {
      return errorCode == RiotConstants.badClaimsErrorCode;
    }

    return false;
  }

  bool _isExactRiotSessionHost(String host) {
    for (final allowedHost in RiotConstants.riotSessionInvalidationHosts) {
      if (host == allowedHost) {
        return true;
      }
    }
    return false;
  }

  String? _extractSafeErrorCode(Object? responseData) {
    Object? rawCode;
    if (responseData is Map) {
      rawCode = responseData['errorCode'];
    } else if (responseData is String) {
      try {
        final decoded = jsonDecode(responseData);
        if (decoded is Map) {
          rawCode = decoded['errorCode'];
        }
      } on FormatException {
        return null;
      }
    }

    if (rawCode is! String) {
      return null;
    }
    final trimmed = rawCode.trim();
    if (!_safeErrorCodePattern.hasMatch(trimmed)) {
      return null;
    }
    return trimmed;
  }
}
