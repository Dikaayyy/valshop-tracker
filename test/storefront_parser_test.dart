import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valshop_tracker/core/constants/riot_constants.dart';
import 'package:valshop_tracker/core/network/dio_factory.dart';
import 'package:valshop_tracker/core/storage/secure_token_storage.dart';
import 'package:valshop_tracker/core/storage/session_wiper.dart';
import 'package:valshop_tracker/features/storefront/data/datasources/riot_store_remote_data_source.dart';
import 'package:valshop_tracker/features/storefront/data/datasources/valorant_api_data_source.dart';
import 'package:valshop_tracker/features/storefront/data/models/storefront_dto.dart';
import 'package:valshop_tracker/features/storefront/data/repositories/storefront_repository_impl.dart';
import 'package:valshop_tracker/features/storefront/domain/entities/storefront.dart';

class _StubHttpClientAdapter implements HttpClientAdapter {
  _StubHttpClientAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>['application/json'],
    },
  );
}

class _InMemorySecureTokenStorage implements SecureTokenStorage {
  final Map<String, String> _map = <String, String>{};

  @override
  Future<void> deleteAll() async => _map.clear();

  @override
  Future<String?> readAccessToken() async => _map['access'];

  @override
  Future<String?> readEntitlementsToken() async => _map['entitlements'];

  @override
  Future<String?> readPuuid() async => _map['puuid'];

  @override
  Future<void> writeAccessToken(String token) async => _map['access'] = token;

  @override
  Future<void> writeEntitlementsToken(String token) async =>
      _map['entitlements'] = token;

  @override
  Future<void> writePuuid(String puuid) async => _map['puuid'] = puuid;
}

void main() {
  group('StorefrontDto.fromJson', () {
    test('parses daily store and BonusStore including OfferID fallback', () {
      final json = <String, dynamic>{
        'SkinsPanelLayout': <String, dynamic>{
          'SingleItemOffers': <String>[
            'uuid-daily-1',
            'uuid-daily-2',
            'uuid-daily-3',
            'uuid-daily-4',
          ],
          'SingleItemOffersRemainingDurationInSeconds': 43200,
        },
        'BonusStore': <String, dynamic>{
          'BonusStoreRemainingDurationInSeconds': 864000,
          'BonusStoreOffers': <Map<String, dynamic>>[
            <String, dynamic>{
              'Offer': <String, dynamic>{
                'OfferID': 'fallback-ignored-1',
                'Rewards': <Map<String, dynamic>>[
                  <String, dynamic>{'ItemID': 'uuid-nm-1'},
                ],
              },
            },
            <String, dynamic>{
              'Offer': <String, dynamic>{
                'OfferID': 'uuid-nm-fallback-2',
                'Rewards': <Map<String, dynamic>>[],
              },
            },
            <String, dynamic>{
              'Offer': <String, dynamic>{
                'OfferID': 'uuid-nm-fallback-3',
              },
            },
            <String, dynamic>{
              'Offer': <String, dynamic>{
                'OfferID': 'fallback-ignored-4',
                'Rewards': <Map<String, dynamic>>[
                  <String, dynamic>{'ItemID': 'uuid-nm-4'},
                ],
              },
            },
            <String, dynamic>{
              'Offer': <String, dynamic>{
                'OfferID': 'fallback-ignored-5',
                'Rewards': <Map<String, dynamic>>[
                  <String, dynamic>{'ItemID': 'uuid-nm-5'},
                ],
              },
            },
            <String, dynamic>{
              'Offer': <String, dynamic>{
                'OfferID': 'fallback-ignored-6',
                'Rewards': <Map<String, dynamic>>[
                  <String, dynamic>{'ItemID': 'uuid-nm-6'},
                ],
              },
            },
          ],
        },
      };

      final dto = StorefrontDto.fromJson(json);

      expect(dto.dailyOfferUuids, <String>[
        'uuid-daily-1',
        'uuid-daily-2',
        'uuid-daily-3',
        'uuid-daily-4',
      ]);
      expect(dto.dailyRemainingDurationInSeconds, 43200);
      expect(dto.bonusStore, isNotNull);
      expect(dto.bonusStore!.remainingDurationInSeconds, 864000);
      expect(dto.bonusStore!.offerUuids, <String>[
        'uuid-nm-1',
        'uuid-nm-fallback-2',
        'uuid-nm-fallback-3',
        'uuid-nm-4',
        'uuid-nm-5',
        'uuid-nm-6',
      ]);
    });

    test('parses storefront without BonusStore key', () {
      final json = <String, dynamic>{
        'SkinsPanelLayout': <String, dynamic>{
          'SingleItemOffers': <String>['u1', 'u2', 'u3', 'u4'],
          'SingleItemOffersRemainingDurationInSeconds': 1000,
        },
      };

      final dto = StorefrontDto.fromJson(json);

      expect(dto.dailyOfferUuids, hasLength(4));
      expect(dto.bonusStore, isNull);
    });

    test('parses storefront with BonusStore set to null', () {
      final json = <String, dynamic>{
        'SkinsPanelLayout': <String, dynamic>{
          'SingleItemOffers': <String>['u1', 'u2', 'u3', 'u4'],
          'SingleItemOffersRemainingDurationInSeconds': 1000,
        },
        'BonusStore': null,
      };

      final dto = StorefrontDto.fromJson(json);

      expect(dto.dailyOfferUuids, hasLength(4));
      expect(dto.bonusStore, isNull);
    });
  });

  group('Catalog matching & unknown skin handling', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('valshop_catalog_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'matches UUIDs case-insensitively and falls back to Skin tidak dikenal',
      () async {
        final riotDio = DioFactory.createRiotDio();
        riotDio.httpClientAdapter = _StubHttpClientAdapter((options) async {
          if (options.uri.toString() == RiotConstants.entitlementsUrl) {
            return _jsonResponse(<String, dynamic>{
              'entitlements_token': 'DUMMY_ENTITLEMENTS_TOKEN',
            });
          }
          if (options.uri.toString() == RiotConstants.userInfoUrl) {
            return _jsonResponse(<String, dynamic>{'sub': 'DUMMY_PUUID'});
          }
          return _jsonResponse(<String, dynamic>{
            'SkinsPanelLayout': <String, dynamic>{
              'SingleItemOffers': <String>[
                'AAA-111',
                'bbb-222',
                'UNKNOWN-UUID-333',
                'ccc-444',
              ],
              'SingleItemOffersRemainingDurationInSeconds': 3600,
            },
            'BonusStore': null,
          });
        });

        final valorantDio = DioFactory.createValorantApiDio();
        valorantDio.httpClientAdapter = _StubHttpClientAdapter((options) async {
          if (options.uri.toString() == RiotConstants.valorantVersionUrl) {
            return _jsonResponse(<String, dynamic>{
              'data': <String, dynamic>{
                'riotClientVersion': 'release-09.00-shipping-1-100',
              },
            });
          }
          return _jsonResponse(<String, dynamic>{
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'uuid': 'aaa-111',
                'displayName': 'Prime Vandal',
                'displayIcon': 'https://media.valorant-api.com/prime.png',
              },
              <String, dynamic>{
                'uuid': 'BBB-222',
                'displayName': 'Reaver Phantom',
                'displayIcon': null,
              },
              <String, dynamic>{
                'uuid': 'CCC-444',
                'displayName': 'Oni Shorty',
                'displayIcon': '',
              },
            ],
          });
        });

        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_ACCESS_TOKEN');

        final repo = StorefrontRepositoryImpl(
          secureStorage: storage,
          sessionWiper: SessionWiper(
            secureStorage: storage,
            clearWebViewCookies: () async => true,
          ),
          riotRemoteDataSource: RiotStoreRemoteDataSource(dio: riotDio),
          valorantApiDataSource: ValorantApiDataSource(
            dio: valorantDio,
            getSupportDirectory: () async => tempDir,
          ),
          clock: () => DateTime.utc(2026, 12, 29, 12),
        );

        final storefront = await repo.fetchStorefront();

        expect(storefront.nightMarket, isNull);
        expect(storefront.dailyOffers, hasLength(4));
        expect(storefront.dailyOffers[0].displayName, 'Prime Vandal');
        expect(
          storefront.dailyOffers[0].displayIcon,
          'https://media.valorant-api.com/prime.png',
        );
        expect(storefront.dailyOffers[1].displayName, 'Reaver Phantom');
        expect(storefront.dailyOffers[1].displayIcon, isNull);
        expect(storefront.dailyOffers[2].displayName, unknownSkinDisplayName);
        expect(storefront.dailyOffers[2].displayIcon, isNull);
        expect(storefront.dailyOffers[3].displayName, 'Oni Shorty');
        expect(storefront.dailyOffers[3].displayIcon, isNull);
      },
    );

    test(
      'ValorantApiDataSource reuses cache for same version and refetches on version change or corruption',
      () async {
        var skinLevelsFetchCount = 0;

        final valorantDio = DioFactory.createValorantApiDio();
        valorantDio.httpClientAdapter = _StubHttpClientAdapter((options) async {
          if (options.uri.toString() == RiotConstants.valorantSkinLevelsUrl) {
            skinLevelsFetchCount++;
            return _jsonResponse(<String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'uuid': 'skin-1',
                  'displayName': 'Fetch #$skinLevelsFetchCount Skin',
                  'displayIcon': 'https://media.valorant-api.com/skin1.png',
                },
              ],
            });
          }
          throw StateError('Unexpected URL');
        });

        final dataSource = ValorantApiDataSource(
          dio: valorantDio,
          getSupportDirectory: () async => tempDir,
        );

        final first = await dataSource.getSkinCatalog('v1');
        expect(skinLevelsFetchCount, 1);
        expect(first['skin-1']?.displayName, 'Fetch #1 Skin');

        // Same version: should read cache and NOT call network.
        final second = await dataSource.getSkinCatalog('v1');
        expect(skinLevelsFetchCount, 1);
        expect(second['skin-1']?.displayName, 'Fetch #1 Skin');

        // Different version: should refetch.
        final third = await dataSource.getSkinCatalog('v2');
        expect(skinLevelsFetchCount, 2);
        expect(third['skin-1']?.displayName, 'Fetch #2 Skin');

        // Corrupted cache file: should refetch even with same version.
        final cacheFile = File(
          '${tempDir.path}${Platform.pathSeparator}${RiotConstants.skinLevelsCacheFileName}',
        );
        await cacheFile.writeAsString('{corrupted-json');

        final fourth = await dataSource.getSkinCatalog('v2');
        expect(skinLevelsFetchCount, 3);
        expect(fourth['skin-1']?.displayName, 'Fetch #3 Skin');
      },
    );
  });
}
