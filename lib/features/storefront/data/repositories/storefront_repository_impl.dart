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

class StorefrontRepositoryImpl implements StorefrontRepository {
  StorefrontRepositoryImpl({
    required this._secureStorage,
    required this._sessionWiper,
    required this._riotRemoteDataSource,
    required this._valorantApiDataSource,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final SecureTokenStorage _secureStorage;
  final SessionWiper _sessionWiper;
  final RiotStoreRemoteDataSource _riotRemoteDataSource;
  final ValorantApiDataSource _valorantApiDataSource;
  final DateTime Function() _clock;

  @override
  Future<Storefront> fetchStorefront() async {
    final accessToken = await _secureStorage.readAccessToken();
    if (accessToken == null || accessToken.trim().isEmpty) {
      await _sessionWiper.wipeSession();
      throw const SessionExpiredFailure();
    }

    try {
      final initialResults = await Future.wait<String>(<Future<String>>[
        _riotRemoteDataSource.fetchEntitlementsToken(accessToken),
        _riotRemoteDataSource.fetchPuuid(accessToken),
        _valorantApiDataSource.fetchRiotClientVersion(),
      ]);

      final entitlementsToken = initialResults[0];
      final puuid = initialResults[1];
      final riotClientVersion = initialResults[2];

      await Future.wait<void>(<Future<void>>[
        _secureStorage.writeEntitlementsToken(entitlementsToken),
        _secureStorage.writePuuid(puuid),
      ]);

      final storefrontDto = await _riotRemoteDataSource.fetchStorefront(
        puuid: puuid,
        accessToken: accessToken,
        entitlementsToken: entitlementsToken,
        riotClientVersion: riotClientVersion,
      );
      final fetchedAt = _clock();

      final catalog = await _valorantApiDataSource.getSkinCatalog(
        riotClientVersion,
      );

      return _mapToEntity(
        dto: storefrontDto,
        catalog: catalog,
        fetchedAt: fetchedAt,
      );
    } on DioException catch (error) {
      throw await _handleDioException(error);
    } on FormatException {
      throw const DataParsingFailure();
    } on AppFailure {
      rethrow;
    } on Object {
      throw const UnexpectedFailure();
    }
  }

  Storefront _mapToEntity({
    required StorefrontDto dto,
    required Map<String, SkinLevelDto> catalog,
    required DateTime fetchedAt,
  }) {
    final dailyOffers = dto.dailyOfferUuids
        .map((uuid) => _resolveSkin(uuid, catalog))
        .toList(growable: false);

    final bonusStore = dto.bonusStore;
    final NightMarket? nightMarket = bonusStore == null
        ? null
        : NightMarket(
            offers: bonusStore.offerUuids
                .map((uuid) => _resolveSkin(uuid, catalog))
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
    Map<String, SkinLevelDto> catalog,
  ) {
    final matched = catalog[uuid.toLowerCase()];
    if (matched == null) {
      return StoreSkinItem(
        uuid: uuid,
        displayName: unknownSkinDisplayName,
      );
    }

    return StoreSkinItem(
      uuid: uuid,
      displayName: matched.displayName,
      displayIcon: matched.displayIcon,
    );
  }

  Future<AppFailure> _handleDioException(DioException error) async {
    if (_shouldWipeSession(error)) {
      await _sessionWiper.wipeSession();
      return const SessionExpiredFailure();
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return const NetworkFailure();
      case DioExceptionType.badCertificate:
        return const NetworkFailure('Koneksi aman gagal diverifikasi.');
      case DioExceptionType.badResponse:
        final statusCode = error.response?.statusCode;
        if (statusCode != null && statusCode >= 500) {
          return ServerFailure(statusCode: statusCode);
        }
        return ServerFailure(
          statusCode: statusCode,
          message: 'Permintaan gagal diproses. Coba lagi.',
        );
      case DioExceptionType.cancel:
      case DioExceptionType.unknown:
        return const NetworkFailure();
    }
  }

  bool _shouldWipeSession(DioException error) {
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
      return _extractErrorCode(error.response?.data) ==
          RiotConstants.badClaimsErrorCode;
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

  String? _extractErrorCode(Object? responseData) {
    if (responseData is Map) {
      final code = responseData['errorCode'];
      return code is String ? code : null;
    }
    if (responseData is String) {
      try {
        final decoded = jsonDecode(responseData);
        if (decoded is Map) {
          final code = decoded['errorCode'];
          return code is String ? code : null;
        }
      } on FormatException {
        return null;
      }
    }
    return null;
  }
}
