import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valshop_tracker/core/constants/riot_constants.dart';
import 'package:valshop_tracker/core/error/failures.dart';
import 'package:valshop_tracker/core/network/dio_factory.dart';
import 'package:valshop_tracker/core/storage/secure_token_storage.dart';
import 'package:valshop_tracker/core/storage/session_wiper.dart';
import 'package:valshop_tracker/core/theme/valorant_theme.dart';
import 'package:valshop_tracker/features/auth/presentation/auth_providers.dart';
import 'package:valshop_tracker/features/storefront/data/datasources/riot_store_remote_data_source.dart';
import 'package:valshop_tracker/features/storefront/data/datasources/valorant_api_data_source.dart';
import 'package:valshop_tracker/features/storefront/data/models/storefront_dto.dart';
import 'package:valshop_tracker/features/storefront/data/repositories/storefront_repository_impl.dart';
import 'package:valshop_tracker/features/storefront/domain/entities/storefront.dart';
import 'package:valshop_tracker/features/storefront/domain/repositories/storefront_repository.dart';
import 'package:valshop_tracker/features/storefront/presentation/storefront_page.dart';
import 'package:valshop_tracker/features/storefront/presentation/storefront_providers.dart';
import 'package:valshop_tracker/features/storefront/presentation/widgets/reset_timer.dart';
import 'package:valshop_tracker/main.dart';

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

  group('Storefront UI & AuthGate widget tests', () {
    testWidgets(
      'renders Daily Store and Night Market without overflow at 360dp width',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_TOKEN');

        final fakeStorefront = Storefront(
          dailyOffers: const <StoreSkinItem>[
            StoreSkinItem(
              uuid: 'd1',
              displayName: 'Protocol 781-A Phantom Level 4',
            ),
            StoreSkinItem(uuid: 'd2', displayName: 'Prime Vandal'),
            StoreSkinItem(uuid: 'd3', displayName: 'Reaver Operator'),
            StoreSkinItem(uuid: 'd4', displayName: unknownSkinDisplayName),
          ],
          dailyRemainingDurationInSeconds: 3661,
          fetchedAt: DateTime.now(),
          nightMarket: const NightMarket(
            offers: <StoreSkinItem>[
              StoreSkinItem(uuid: 'n1', displayName: 'Oni Phantom'),
              StoreSkinItem(uuid: 'n2', displayName: 'Ion Sheriff'),
              StoreSkinItem(uuid: 'n3', displayName: 'Forsaken Vandal'),
              StoreSkinItem(uuid: 'n4', displayName: 'Gaia Ghost'),
              StoreSkinItem(uuid: 'n5', displayName: 'Sovereign Guardian'),
              StoreSkinItem(uuid: 'n6', displayName: 'Magepunk Spectre'),
            ],
            remainingDurationInSeconds: 172800,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              storefrontRepositoryProvider.overrideWithValue(
                _FakeStorefrontRepository(() async => fakeStorefront),
              ),
            ],
            child: const MaterialApp(home: AuthGate()),
          ),
        );

        await tester.pump();
        await tester.pump();

        expect(find.text('Daily Store'), findsOneWidget);
        expect(find.text('Night Market'), findsOneWidget);
        expect(find.text('Protocol 781-A Phantom Level 4'), findsOneWidget);
        expect(find.text(unknownSkinDisplayName), findsOneWidget);
        expect(find.byIcon(Icons.image_not_supported_outlined), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'omits Night Market section completely when inactive',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_TOKEN');

        final fakeStorefront = Storefront(
          dailyOffers: const <StoreSkinItem>[
            StoreSkinItem(uuid: 'd1', displayName: 'Prime Vandal'),
            StoreSkinItem(uuid: 'd2', displayName: 'Reaver Vandal'),
            StoreSkinItem(uuid: 'd3', displayName: 'Oni Phantom'),
            StoreSkinItem(uuid: 'd4', displayName: 'Ion Operator'),
          ],
          dailyRemainingDurationInSeconds: 1200,
          fetchedAt: DateTime.now(),
          nightMarket: null,
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              storefrontRepositoryProvider.overrideWithValue(
                _FakeStorefrontRepository(() async => fakeStorefront),
              ),
            ],
            child: const MaterialApp(home: AuthGate()),
          ),
        );

        await tester.pump();
        await tester.pump();

        expect(find.text('Daily Store'), findsOneWidget);
        expect(find.text('Night Market'), findsNothing);
        expect(find.byType(GridView), findsNothing);
        expect(find.byType(ResetTimer), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ResetTimer counts down to zero and shows refresh prompt without auto-loop',
      (tester) async {
        var current = DateTime.utc(2026, 12, 29, 10, 0, 0);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ResetTimer(
                fetchedAt: current,
                remainingDurationInSeconds: 2,
                now: () => current,
              ),
            ),
          ),
        );

        expect(find.text('Reset dalam 00:00:02'), findsOneWidget);

        current = current.add(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 1));

        expect(
          find.text('Toko sudah reset — ketuk Refresh untuk memperbarui'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AuthGate routes SessionExpiredFailure to Login screen with Sesi berakhir and Login ulang',
      (tester) async {
        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_TOKEN');

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              storefrontRepositoryProvider.overrideWithValue(
                _FakeStorefrontRepository(() async {
                  await storage.deleteAll();
                  throw const SessionExpiredFailure(
                    'Sesi berakhir. Silakan login ulang.',
                    StorefrontFailureStage.storefront,
                    401,
                  );
                }),
              ),
            ],
            child: const MaterialApp(home: AuthGate()),
          ),
        );

        await tester.pump();
        await tester.pump();

        expect(find.text('Sesi berakhir'), findsOneWidget);
        expect(find.text('Login ulang'), findsOneWidget);
        expect(find.byType(StorefrontPage), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'error screen displays Coba lagi and safe debug details in debug mode',
      (tester) async {
        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_TOKEN');

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              storefrontRepositoryProvider.overrideWithValue(
                _FakeStorefrontRepository(() async {
                  throw const ServerFailure(
                    stage: StorefrontFailureStage.storefront,
                    statusCode: 400,
                    errorCode: 'INVALID_HEADERS',
                  );
                }),
              ),
            ],
            child: const MaterialApp(home: AuthGate()),
          ),
        );

        await tester.pump();
        await tester.pump();

        expect(find.text('Coba lagi'), findsOneWidget);
        expect(find.text('Jenis: ServerFailure'), findsOneWidget);
        expect(find.text('Tahap: storefront'), findsOneWidget);
        expect(find.text('HTTP: 400'), findsOneWidget);
        expect(find.text('errorCode: INVALID_HEADERS'), findsOneWidget);
      },
    );

    test(
      'parses VP prices, Night Market discounts, and best-effort content tier enrichment',
      () async {
        final tempDir =
            await Directory.systemTemp.createTemp('valshop_tier_test_');
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        final dto = StorefrontDto.fromJson(<String, dynamic>{
          'SkinsPanelLayout': <String, dynamic>{
            'SingleItemOffers': <String>['daily-1'],
            'SingleItemStoreOffers': <Map<String, dynamic>>[
              <String, dynamic>{
                'OfferID': 'daily-1',
                'Cost': <String, dynamic>{
                  RiotConstants.valorantPointsCurrencyId: 1775,
                },
              },
            ],
            'SingleItemOffersRemainingDurationInSeconds': 3600,
          },
          'BonusStore': <String, dynamic>{
            'BonusStoreRemainingDurationInSeconds': 86400,
            'BonusStoreOffers': <Map<String, dynamic>>[
              <String, dynamic>{
                'Offer': <String, dynamic>{
                  'OfferID': 'nm-offer',
                  'Cost': <String, dynamic>{
                    RiotConstants.valorantPointsCurrencyId: 1775,
                  },
                  'Rewards': <Map<String, dynamic>>[
                    <String, dynamic>{'ItemID': 'nm-1'},
                  ],
                },
                'DiscountCosts': <String, dynamic>{
                  RiotConstants.valorantPointsCurrencyId: 1154,
                },
                'DiscountPercent': 35,
              },
            ],
          },
        });

        expect(dto.dailyOfferPricesVp['daily-1'], 1775);
        expect(dto.bonusStore!.offerDetails.single.priceVp, 1775);
        expect(dto.bonusStore!.offerDetails.single.discountedPriceVp, 1154);
        expect(dto.bonusStore!.offerDetails.single.discountPercent, 35);

        final valorantDio = DioFactory.createValorantApiDio();
        valorantDio.httpClientAdapter = _StubHttpClientAdapter((options) async {
          final url = options.uri.toString();
          if (url == RiotConstants.valorantContentTiersUrl) {
            return _jsonResponse(<String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'uuid': 'tier-premium',
                  'displayName': 'Premium Edition',
                  'highlightColor': 'd1548d33',
                  'displayIcon': 'https://media.valorant-api.com/premium.png',
                },
              ],
            });
          }
          if (url == RiotConstants.valorantWeaponsUrl) {
            return _jsonResponse(<String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'displayName': 'Vandal',
                  'skins': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'contentTierUuid': 'TIER-PREMIUM',
                      'levels': <Map<String, dynamic>>[
                        <String, dynamic>{'uuid': 'DAILY-1'},
                      ],
                    },
                  ],
                },
                <String, dynamic>{
                  'displayName': 'Melee',
                  'skins': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'contentTierUuid': 'TIER-PREMIUM',
                      'levels': <Map<String, dynamic>>[
                        <String, dynamic>{'uuid': 'KNIFE-1'},
                      ],
                    },
                  ],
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
        final tierMap = await dataSource.getSkinTierMap('v1');
        expect(tierMap['daily-1']?.displayName, 'Premium Edition');
        expect(tierMap['daily-1']?.highlightColorHex, '#D1548D');
        expect(tierMap['daily-1']?.weaponName, 'Vandal');
        expect(tierMap['knife-1']?.weaponName, 'Melee');
        expect(
          tierMap['daily-1']?.displayIcon,
          'https://media.valorant-api.com/premium.png',
        );
      },
    );

    testWidgets(
      'renders tier label, VP prices, and Night Market discount badge at 360dp width',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_TOKEN');

        final fakeStorefront = Storefront(
          dailyOffers: const <StoreSkinItem>[
            StoreSkinItem(
              uuid: 'd1',
              displayName: 'Prime Vandal',
              priceVp: 1775,
              tier: SkinTierInfo(
                displayName: 'Premium Edition',
                highlightColorHex: '#D1548D',
              ),
            ),
          ],
          dailyRemainingDurationInSeconds: 3600,
          fetchedAt: DateTime.now(),
          nightMarket: const NightMarket(
            offers: <StoreSkinItem>[
              StoreSkinItem(
                uuid: 'n1',
                displayName: 'Ion Sheriff',
                priceVp: 1775,
                discountedPriceVp: 1154,
                discountPercent: 35,
                tier: SkinTierInfo(
                  displayName: 'Premium Edition',
                  highlightColorHex: '#D1548D',
                ),
              ),
            ],
            remainingDurationInSeconds: 86400,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              storefrontRepositoryProvider.overrideWithValue(
                _FakeStorefrontRepository(() async => fakeStorefront),
              ),
            ],
            child: const MaterialApp(home: AuthGate()),
          ),
        );

        await tester.pump();
        await tester.pump();

        expect(find.text('PREMIUM EDITION'), findsOneWidget);
        expect(find.text('VANDAL'), findsOneWidget);
        expect(find.text('1,775'), findsNWidgets(2));
        expect(find.text('-35%'), findsOneWidget);
        expect(find.text('1,154'), findsOneWidget);
        expect(find.byType(ValorantPointsIcon), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Logout button opens confirmation modal; Batal keeps session and Logout wipes it',
      (tester) async {
        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_TOKEN');

        final fakeStorefront = Storefront(
          dailyOffers: const <StoreSkinItem>[
            StoreSkinItem(uuid: 'd1', displayName: 'Prime Vandal'),
          ],
          dailyRemainingDurationInSeconds: 3600,
          fetchedAt: DateTime.now(),
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              storefrontRepositoryProvider.overrideWithValue(
                _FakeStorefrontRepository(() async => fakeStorefront),
              ),
              sessionWiperProvider.overrideWithValue(
                SessionWiper(
                  secureStorage: storage,
                  clearWebViewCookies: () async => true,
                ),
              ),
            ],
            child: const MaterialApp(home: AuthGate()),
          ),
        );

        await tester.pump();
        await tester.pump();

        // Tap Logout -> modal opens, session intact.
        await tester.tap(find.byIcon(Icons.logout));
        await tester.pumpAndSettle();
        expect(find.text('KELUAR DARI AKUN?'), findsOneWidget);
        expect(find.text('BATAL'), findsOneWidget);
        expect(find.text('LOGOUT'), findsOneWidget);

        // Tap BATAL -> stays on Storefront, token still stored.
        await tester.tap(find.text('BATAL'));
        await tester.pumpAndSettle();
        expect(find.byType(StorefrontPage), findsOneWidget);
        expect(await storage.readAccessToken(), 'DUMMY_TOKEN');

        // Tap Logout again -> confirm LOGOUT -> session wiped & returns to Login.
        await tester.tap(find.byIcon(Icons.logout));
        await tester.pumpAndSettle();
        await tester.tap(find.text('LOGOUT'));
        await tester.pumpAndSettle();
        expect(find.byType(StorefrontPage), findsNothing);
        expect(await storage.readAccessToken(), isNull);
      },
    );

    test(
      'parses Daily Store and Night Market prices with Rewards/OfferID matching and handles missing prices safely',
      () async {
        final dtoWithPrices = StorefrontDto.fromJson(<String, dynamic>{
          'SkinsPanelLayout': <String, dynamic>{
            'SingleItemOffers': <String>[
              'DAILY-REWARD-ID',
              'DAILY-OFFER-ID',
              'DAILY-NO-PRICE',
              'DAILY-OTHER-CURRENCY',
            ],
            'SingleItemStoreOffers': <Map<String, dynamic>>[
              <String, dynamic>{
                'OfferID': 'different-offer-id',
                'Rewards': <Map<String, dynamic>>[
                  <String, dynamic>{'ItemID': 'daily-reward-id'},
                ],
                'Cost': <String, dynamic>{
                  RiotConstants.valorantPointsCurrencyId.toUpperCase(): 2175,
                },
              },
              <String, dynamic>{
                'OfferID': 'daily-offer-id',
                'Cost': <String, dynamic>{
                  RiotConstants.valorantPointsCurrencyId: 1775,
                },
              },
              <String, dynamic>{
                'OfferID': 'daily-other-currency',
                'Cost': <String, dynamic>{
                  'e59aa87c-4cbf-517a-5983-6e81511be9b7': 10,
                },
              },
            ],
            'SingleItemOffersRemainingDurationInSeconds': 7200,
          },
          'BonusStore': <String, dynamic>{
            'BonusStoreRemainingDurationInSeconds': 86400,
            'BonusStoreOffers': <Map<String, dynamic>>[
              <String, dynamic>{
                'Offer': <String, dynamic>{
                  'OfferID': 'nm-offer-1',
                  'Cost': <String, dynamic>{
                    RiotConstants.valorantPointsCurrencyId.toUpperCase(): 1775,
                  },
                  'Rewards': <Map<String, dynamic>>[
                    <String, dynamic>{'ItemID': 'NM-SKIN-1'},
                  ],
                },
                'DiscountCosts': <String, dynamic>{
                  RiotConstants.valorantPointsCurrencyId: 1065,
                },
                'DiscountPercent': 40,
              },
              <String, dynamic>{
                'Offer': <String, dynamic>{
                  'OfferID': 'nm-skin-no-price',
                },
              },
            ],
          },
        });

        expect(dtoWithPrices.dailyOfferPricesVp['daily-reward-id'], 2175);
        expect(dtoWithPrices.dailyOfferPricesVp['daily-offer-id'], 1775);
        expect(dtoWithPrices.dailyOfferPricesVp['daily-no-price'], isNull);
        expect(
          dtoWithPrices.dailyOfferPricesVp['daily-other-currency'],
          isNull,
        );

        final nmOffers = dtoWithPrices.bonusStore!.offerDetails;
        expect(nmOffers, hasLength(2));
        expect(nmOffers[0].priceVp, 1775);
        expect(nmOffers[0].discountedPriceVp, 1065);
        expect(nmOffers[0].discountPercent, 40);
        expect(nmOffers[1].priceVp, isNull);
        expect(nmOffers[1].discountedPriceVp, isNull);
        expect(nmOffers[1].discountPercent, isNull);

        // Storefront without SingleItemStoreOffers or Night Market price fields.
        final dtoWithoutPrices = StorefrontDto.fromJson(<String, dynamic>{
          'SkinsPanelLayout': <String, dynamic>{
            'SingleItemOffers': <String>['u1', 'u2', 'u3', 'u4'],
            'SingleItemOffersRemainingDurationInSeconds': 3600,
          },
          'BonusStore': <String, dynamic>{
            'BonusStoreRemainingDurationInSeconds': 1000,
            'BonusStoreOffers': <Map<String, dynamic>>[
              <String, dynamic>{
                'Offer': <String, dynamic>{
                  'OfferID': 'nm-no-cost',
                  'Cost': null,
                },
                'DiscountCosts': null,
                'DiscountPercent': null,
              },
            ],
          },
        });

        expect(dtoWithoutPrices.dailyOfferPricesVp, isEmpty);
        expect(dtoWithoutPrices.bonusStore!.offerDetails.single.priceVp, isNull);
        expect(
          dtoWithoutPrices.bonusStore!.offerDetails.single.discountedPriceVp,
          isNull,
        );
        expect(
          dtoWithoutPrices.bonusStore!.offerDetails.single.discountPercent,
          isNull,
        );
      },
    );

    testWidgets(
      'renders strikethrough original price, discount price, discount percent, and hides missing prices at 360dp without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_TOKEN');

        final fakeStorefront = Storefront(
          dailyOffers: const <StoreSkinItem>[
            StoreSkinItem(
              uuid: 'd1',
              displayName: 'Protocol 781-A Phantom Very Long Skin Name',
              priceVp: 2475,
            ),
            StoreSkinItem(
              uuid: 'd2',
              displayName: 'Skin Tanpa Harga',
            ),
          ],
          dailyRemainingDurationInSeconds: 3600,
          fetchedAt: DateTime.now(),
          nightMarket: const NightMarket(
            offers: <StoreSkinItem>[
              StoreSkinItem(
                uuid: 'n1',
                displayName: 'Spectrum Waveform Knife Extended Name',
                priceVp: 5350,
                discountedPriceVp: 3210,
                discountPercent: 40,
              ),
              StoreSkinItem(
                uuid: 'n2',
                displayName: 'Night Market Tanpa Harga',
              ),
            ],
            remainingDurationInSeconds: 86400,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              storefrontRepositoryProvider.overrideWithValue(
                _FakeStorefrontRepository(() async => fakeStorefront),
              ),
            ],
            child: const MaterialApp(home: AuthGate()),
          ),
        );

        await tester.pump();
        await tester.pump();

        // Daily Store: 1 card with price, 1 card without price.
        expect(find.text('2,475'), findsOneWidget);

        // Night Market: original price struck through, discounted price, and discount badge.
        final originalPriceWidget = tester.widget<Text>(find.text('5,350'));
        expect(
          originalPriceWidget.style?.decoration,
          TextDecoration.lineThrough,
        );
        expect(find.text('3,210'), findsOneWidget);
        expect(find.text('-40%'), findsOneWidget);

        // Only 2 cards have prices (1 Daily + 1 Night Market), so only 2 VP icons rendered.
        expect(find.byType(ValorantPointsIcon), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'parses Night Market IsSeen true, false, missing, and null accurately',
      () {
        final dto = StorefrontDto.fromJson(<String, dynamic>{
          'SkinsPanelLayout': <String, dynamic>{
            'SingleItemOffers': <String>['daily-1'],
            'SingleItemOffersRemainingDurationInSeconds': 3600,
          },
          'BonusStore': <String, dynamic>{
            'BonusStoreRemainingDurationInSeconds': 86400,
            'BonusStoreOffers': <Map<String, dynamic>>[
              <String, dynamic>{
                'Offer': <String, dynamic>{
                  'OfferID': 'nm-seen-true',
                },
                'IsSeen': true,
              },
              <String, dynamic>{
                'Offer': <String, dynamic>{
                  'OfferID': 'nm-seen-false',
                },
                'IsSeen': false,
              },
              <String, dynamic>{
                'Offer': <String, dynamic>{
                  'OfferID': 'nm-seen-missing',
                },
              },
              <String, dynamic>{
                'Offer': <String, dynamic>{
                  'OfferID': 'nm-seen-null',
                },
                'IsSeen': null,
              },
            ],
          },
        });

        final details = dto.bonusStore!.offerDetails;
        expect(details, hasLength(4));
        expect(details[0].uuid, 'nm-seen-true');
        expect(details[0].isSeen, isTrue);
        expect(details[1].uuid, 'nm-seen-false');
        expect(details[1].isSeen, isFalse);
        expect(details[2].uuid, 'nm-seen-missing');
        expect(details[2].isSeen, isFalse);
        expect(details[3].uuid, 'nm-seen-null');
        expect(details[3].isSeen, isFalse);
      },
    );

    testWidgets(
      'Night Market closed cards hide skin info until Tampilkan semua is confirmed locally without network requests',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_TOKEN');

        var fetchCount = 0;
        final fakeStorefront = Storefront(
          dailyOffers: const <StoreSkinItem>[
            StoreSkinItem(
              uuid: 'd1',
              displayName: 'Prime Vandal',
              priceVp: 1775,
            ),
          ],
          dailyRemainingDurationInSeconds: 3600,
          fetchedAt: DateTime.now(),
          nightMarket: const NightMarket(
            offers: <StoreSkinItem>[
              StoreSkinItem(
                uuid: 'n1',
                displayName: 'Visible Oni Phantom',
                priceVp: 1775,
                discountedPriceVp: 1243,
                discountPercent: 30,
                isSeen: true,
              ),
              StoreSkinItem(
                uuid: 'n2',
                displayName: 'Hidden Reaver Vandal',
                displayIcon: 'https://media.valorant-api.com/hidden.png',
                priceVp: 1775,
                discountedPriceVp: 994,
                discountPercent: 44,
                isSeen: false,
              ),
              StoreSkinItem(
                uuid: 'n3',
                displayName: 'Hidden Ion Operator',
                priceVp: 1775,
                discountedPriceVp: 1065,
                discountPercent: 40,
                isSeen: false,
              ),
            ],
            remainingDurationInSeconds: 86400,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              storefrontRepositoryProvider.overrideWithValue(
                _FakeStorefrontRepository(() async {
                  fetchCount++;
                  return fakeStorefront;
                }),
              ),
            ],
            child: const MaterialApp(home: AuthGate()),
          ),
        );

        await tester.pump();
        await tester.pump();

        expect(fetchCount, 1);

        // Daily Store unaffected.
        expect(find.text('Prime Vandal'), findsOneWidget);

        // Seen card displays normally.
        expect(find.text('Visible Oni Phantom'), findsOneWidget);
        expect(find.text('1,243'), findsOneWidget);
        expect(find.text('-30%'), findsOneWidget);

        // Unseen cards are closed: hide name, price, discount, and image.
        expect(find.text('Belum dibuka di game'), findsNWidgets(2));
        expect(find.text('Hidden Reaver Vandal'), findsNothing);
        expect(find.text('Hidden Ion Operator'), findsNothing);
        expect(find.text('994'), findsNothing);
        expect(find.text('-44%'), findsNothing);
        expect(find.text('1,065'), findsNothing);
        expect(find.text('-40%'), findsNothing);
        expect(find.byType(Image), findsNothing);

        // Tampilkan semua button is visible; tapping opens confirmation dialog.
        expect(find.text('Tampilkan semua'), findsOneWidget);
        await tester.ensureVisible(find.text('Tampilkan semua'));
        await tester.tap(find.text('Tampilkan semua'));
        await tester.pumpAndSettle();

        expect(find.text('TAMPILKAN SEMUA?'), findsOneWidget);
        expect(find.text('BATAL'), findsOneWidget);
        expect(find.text('TAMPILKAN'), findsOneWidget);

        // Cancel keeps cards hidden and sends 0 requests.
        await tester.tap(find.text('BATAL'));
        await tester.pumpAndSettle();
        expect(find.text('Belum dibuka di game'), findsNWidgets(2));
        expect(find.text('Hidden Reaver Vandal'), findsNothing);
        expect(fetchCount, 1);

        // Confirm reveals all cards locally without sending any request.
        await tester.tap(find.text('Tampilkan semua'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('TAMPILKAN'));
        await tester.pumpAndSettle();

        expect(find.text('Belum dibuka di game'), findsNothing);
        expect(find.text('Tampilkan semua'), findsNothing);
        expect(find.text('Hidden Reaver Vandal'), findsOneWidget);
        expect(find.text('Hidden Ion Operator'), findsOneWidget);
        expect(find.text('994'), findsOneWidget);
        expect(find.text('-44%'), findsOneWidget);
        expect(find.text('1,065'), findsOneWidget);
        expect(find.text('-40%'), findsOneWidget);
        expect(fetchCount, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'hides Tampilkan semua button when all Night Market cards are already IsSeen true',
      (tester) async {
        final storage = _InMemorySecureTokenStorage();
        await storage.writeAccessToken('DUMMY_TOKEN');

        final fakeStorefront = Storefront(
          dailyOffers: const <StoreSkinItem>[
            StoreSkinItem(uuid: 'd1', displayName: 'Prime Vandal'),
          ],
          dailyRemainingDurationInSeconds: 3600,
          fetchedAt: DateTime.now(),
          nightMarket: const NightMarket(
            offers: <StoreSkinItem>[
              StoreSkinItem(
                uuid: 'n1',
                displayName: 'Visible Oni Phantom',
                isSeen: true,
              ),
            ],
            remainingDurationInSeconds: 86400,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              secureTokenStorageProvider.overrideWithValue(storage),
              storefrontRepositoryProvider.overrideWithValue(
                _FakeStorefrontRepository(() async => fakeStorefront),
              ),
            ],
            child: const MaterialApp(home: AuthGate()),
          ),
        );

        await tester.pump();
        await tester.pump();

        expect(find.text('Visible Oni Phantom'), findsOneWidget);
        expect(find.text('Belum dibuka di game'), findsNothing);
        expect(find.text('Tampilkan semua'), findsNothing);
      },
    );
  });
}

class _FakeStorefrontRepository implements StorefrontRepository {
  _FakeStorefrontRepository(this._onFetch);

  final Future<Storefront> Function() _onFetch;

  @override
  Future<Storefront> fetchStorefront() => _onFetch();
}
