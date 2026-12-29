import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valshop_tracker/core/constants/riot_constants.dart';
import 'package:valshop_tracker/core/error/failures.dart';
import 'package:valshop_tracker/core/network/dio_factory.dart';
import 'package:valshop_tracker/core/storage/secure_token_storage.dart';
import 'package:valshop_tracker/core/storage/session_wiper.dart';
import 'package:valshop_tracker/features/auth/presentation/auth_providers.dart';
import 'package:valshop_tracker/features/storefront/data/datasources/riot_store_remote_data_source.dart';
import 'package:valshop_tracker/features/storefront/data/datasources/valorant_api_data_source.dart';
import 'package:valshop_tracker/features/storefront/data/repositories/storefront_repository_impl.dart';
import 'package:valshop_tracker/features/storefront/presentation/storefront_providers.dart';

class _RecordingHttpClientAdapter implements HttpClientAdapter {
  _RecordingHttpClientAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<RequestOptions> capturedRequests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    capturedRequests.add(options);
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

class _FakeSecureTokenStorage implements SecureTokenStorage {
  final Map<String, String> _values = <String, String>{};
  int deleteAllCalls = 0;
  int writeEntitlementsCalls = 0;
  int writePuuidCalls = 0;

  @override
  Future<void> deleteAll() async {
    deleteAllCalls++;
    _values.clear();
  }

  @override
  Future<String?> readAccessToken() async => _values['access'];

  @override
  Future<String?> readEntitlementsToken() async => _values['entitlements'];

  @override
  Future<String?> readPuuid() async => _values['puuid'];

  @override
  Future<void> writeAccessToken(String token) async =>
      _values['access'] = token;

  @override
  Future<void> writeEntitlementsToken(String token) async {
    writeEntitlementsCalls++;
    _values['entitlements'] = token;
  }

  @override
  Future<void> writePuuid(String puuid) async {
    writePuuidCalls++;
    _values['puuid'] = puuid;
  }
}

void main() {
  group('Riot storefront request headers & Dio configuration', () {
    test(
      'sends all required headers with exact capitalization, preserveHeaderCase true, and followRedirects false',
      () async {
        final riotDio = DioFactory.createRiotDio();
        final adapter = _RecordingHttpClientAdapter((options) async {
          return _jsonResponse(<String, dynamic>{
            'SkinsPanelLayout': <String, dynamic>{
              'SingleItemOffers': <String>['u1', 'u2', 'u3', 'u4'],
              'SingleItemOffersRemainingDurationInSeconds': 1234,
            },
          });
        });
        riotDio.httpClientAdapter = adapter;

        final dataSource = RiotStoreRemoteDataSource(dio: riotDio);
        await dataSource.fetchStorefront(
          puuid: 'DUMMY_PUUID',
          accessToken: 'DUMMY_ACCESS_TOKEN',
          entitlementsToken: 'DUMMY_ENTITLEMENTS_TOKEN',
          riotClientVersion: 'release-09.00-shipping-1-123456',
        );

        expect(adapter.capturedRequests, hasLength(1));
        final req = adapter.capturedRequests.single;

        expect(req.method, 'POST');
        expect(
          req.uri.toString(),
          'https://pd.ap.a.pvp.net/store/v3/storefront/DUMMY_PUUID',
        );
        expect(req.data, <String, dynamic>{});
        expect(req.preserveHeaderCase, isTrue);
        expect(req.followRedirects, isFalse);

        final headerKeys = req.headers.keys.toSet();
        expect(
          headerKeys,
          containsAll(<String>[
            'Authorization',
            'X-Riot-Entitlements-JWT',
            'X-Riot-ClientVersion',
            'X-Riot-ClientPlatform',
            'Content-Type',
          ]),
        );

        expect(req.headers['Authorization'], 'Bearer DUMMY_ACCESS_TOKEN');
        expect(
          req.headers['X-Riot-Entitlements-JWT'],
          'DUMMY_ENTITLEMENTS_TOKEN',
        );
        expect(
          req.headers['X-Riot-ClientVersion'],
          'release-09.00-shipping-1-123456',
        );
        expect(req.headers['Content-Type'], 'application/json');

        final expectedPlatform = base64Encode(
          utf8.encode(RiotConstants.clientPlatformJson),
        );
        expect(req.headers['X-Riot-ClientPlatform'], expectedPlatform);
        expect(
          utf8.decode(base64Decode(req.headers['X-Riot-ClientPlatform'] as String)),
          '{"platformType":"PC","platformOS":"Windows",'
          '"platformOSVersion":"10.0.19042.1.256.64bit",'
          '"platformChipset":"Unknown"}',
        );
      },
    );

    test(
      'valorant-api.com Dio instance has no Authorization header',
      () async {
        final valorantDio = DioFactory.createValorantApiDio();
        expect(
          valorantDio.options.headers.keys
              .map((k) => k.toLowerCase())
              .contains('authorization'),
          isFalse,
        );

        final adapter = _RecordingHttpClientAdapter((options) async {
          if (options.uri.toString() == RiotConstants.valorantVersionUrl) {
            return _jsonResponse(<String, dynamic>{
              'data': <String, dynamic>{'riotClientVersion': 'v1'},
            });
          }
          return _jsonResponse(<String, dynamic>{'data': <Object>[]});
        });
        valorantDio.httpClientAdapter = adapter;

        final tempDir =
            await Directory.systemTemp.createTemp('valshop_valapi_test_');
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        final dataSource = ValorantApiDataSource(
          dio: valorantDio,
          getSupportDirectory: () async => tempDir,
        );
        await dataSource.fetchRiotClientVersion();
        await dataSource.getSkinCatalog('v1');

        expect(adapter.capturedRequests, hasLength(2));
        for (final req in adapter.capturedRequests) {
          expect(
            req.headers.keys
                .map((k) => k.toLowerCase())
                .contains('authorization'),
            isFalse,
          );
        }
      },
    );
  });

  group('Initial 3 requests run in parallel via Future.wait', () {
    test('dispatches entitlements, userinfo, and version concurrently', () async {
      final entitlementsStarted = Completer<void>();
      final userInfoStarted = Completer<void>();
      final versionStarted = Completer<void>();
      final releaseAll = Completer<void>();

      final riotDio = DioFactory.createRiotDio();
      riotDio.httpClientAdapter = _RecordingHttpClientAdapter((options) async {
        final url = options.uri.toString();
        if (url == RiotConstants.entitlementsUrl) {
          entitlementsStarted.complete();
          await releaseAll.future;
          return _jsonResponse(<String, dynamic>{
            'entitlements_token': 'DUMMY_ENTITLEMENTS_TOKEN',
          });
        }
        if (url == RiotConstants.userInfoUrl) {
          userInfoStarted.complete();
          await releaseAll.future;
          return _jsonResponse(<String, dynamic>{'sub': 'DUMMY_PUUID'});
        }
        return _jsonResponse(<String, dynamic>{
          'SkinsPanelLayout': <String, dynamic>{
            'SingleItemOffers': <String>['u1', 'u2', 'u3', 'u4'],
            'SingleItemOffersRemainingDurationInSeconds': 100,
          },
        });
      });

      final valorantDio = DioFactory.createValorantApiDio();
      valorantDio.httpClientAdapter =
          _RecordingHttpClientAdapter((options) async {
        final url = options.uri.toString();
        if (url == RiotConstants.valorantVersionUrl) {
          versionStarted.complete();
          await releaseAll.future;
          return _jsonResponse(<String, dynamic>{
            'data': <String, dynamic>{'riotClientVersion': 'v1'},
          });
        }
        return _jsonResponse(<String, dynamic>{
          'data': <Map<String, dynamic>>[
            <String, dynamic>{
              'uuid': 'u1',
              'displayName': 'Skin 1',
              'displayIcon': null,
            },
          ],
        });
      });

      final tempDir =
          await Directory.systemTemp.createTemp('valshop_parallel_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final storage = _FakeSecureTokenStorage();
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
      );

      final fetchFuture = repo.fetchStorefront();

      // If any of these 3 requests awaited another sequentially, this would time out.
      await Future.wait<void>(<Future<void>>[
        entitlementsStarted.future,
        userInfoStarted.future,
        versionStarted.future,
      ]).timeout(const Duration(seconds: 2));

      releaseAll.complete();
      final storefront = await fetchFuture;
      expect(storefront.dailyOffers, hasLength(4));
      expect(await storage.readEntitlementsToken(), 'DUMMY_ENTITLEMENTS_TOKEN');
      expect(await storage.readPuuid(), 'DUMMY_PUUID');
    });
  });

  group('Session expiration flow: data layer -> SessionWiper -> AuthController', () {
    Future<({
      ProviderContainer container,
      _FakeSecureTokenStorage storage,
      int Function() cookieClears,
    })> createWiredContainer({
      required Future<ResponseBody> Function(RequestOptions options) riotHandler,
      Future<ResponseBody> Function(RequestOptions options)? valorantHandler,
    }) async {
      final storage = _FakeSecureTokenStorage();
      await storage.writeAccessToken('DUMMY_ACCESS_TOKEN');
      var clearCookiesCount = 0;

      final wiper = SessionWiper(
        secureStorage: storage,
        clearWebViewCookies: () async {
          clearCookiesCount++;
          return true;
        },
      );

      final riotDio = DioFactory.createRiotDio()
        ..httpClientAdapter = _RecordingHttpClientAdapter(riotHandler);
      final valorantDio = DioFactory.createValorantApiDio()
        ..httpClientAdapter = _RecordingHttpClientAdapter(
          valorantHandler ??
              (options) async {
                if (options.uri.toString() == RiotConstants.valorantVersionUrl) {
                  return _jsonResponse(<String, dynamic>{
                    'data': <String, dynamic>{'riotClientVersion': 'v1'},
                  });
                }
                return _jsonResponse(<String, dynamic>{'data': <Object>[]});
              },
        );

      final tempDir =
          await Directory.systemTemp.createTemp('valshop_session_flow_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          secureTokenStorageProvider.overrideWithValue(storage),
          sessionWiperProvider.overrideWithValue(wiper),
          riotDioProvider.overrideWithValue(riotDio),
          valorantApiDioProvider.overrideWithValue(valorantDio),
          valorantApiDataSourceProvider.overrideWithValue(
            ValorantApiDataSource(
              dio: valorantDio,
              getSupportDirectory: () async => tempDir,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Ensure auth starts authenticated.
      final initialAuth = await container.read(authControllerProvider.future);
      expect(initialAuth, AuthStatus.authenticated);

      return (
        container: container,
        storage: storage,
        cookieClears: () => clearCookiesCount,
      );
    }

    test(
      '401 from entitlements host wipes session, returns SessionExpiredFailure, and updates AuthController',
      () async {
        final env = await createWiredContainer(
          riotHandler: (options) async {
            if (options.uri.toString() == RiotConstants.entitlementsUrl) {
              return _jsonResponse(
                <String, dynamic>{'errorCode': 'UNAUTHORIZED'},
                statusCode: 401,
              );
            }
            return _jsonResponse(<String, dynamic>{'sub': 'DUMMY_PUUID'});
          },
        );

        await expectLater(
          env.container.read(storefrontControllerProvider.future),
          throwsA(isA<SessionExpiredFailure>()),
        );

        expect(env.storage.deleteAllCalls, 1);
        expect(env.cookieClears(), 1);
        expect(
          env.container.read(authControllerProvider).value,
          AuthStatus.sessionExpired,
        );
      },
    );

    test(
      '403 from auth host wipes session, returns SessionExpiredFailure, and updates AuthController',
      () async {
        final env = await createWiredContainer(
          riotHandler: (options) async {
            if (options.uri.toString() == RiotConstants.userInfoUrl) {
              return _jsonResponse(
                <String, dynamic>{'error': 'forbidden'},
                statusCode: 403,
              );
            }
            return _jsonResponse(<String, dynamic>{
              'entitlements_token': 'DUMMY_ENTITLEMENTS_TOKEN',
            });
          },
        );

        await expectLater(
          env.container.read(storefrontControllerProvider.future),
          throwsA(isA<SessionExpiredFailure>()),
        );

        expect(env.storage.deleteAllCalls, 1);
        expect(env.cookieClears(), 1);
        expect(
          env.container.read(authControllerProvider).value,
          AuthStatus.sessionExpired,
        );
      },
    );

    test(
      '400 BAD_CLAIMS from pd host wipes session, returns SessionExpiredFailure, and updates AuthController',
      () async {
        final env = await createWiredContainer(
          riotHandler: (options) async {
            final url = options.uri.toString();
            if (url == RiotConstants.entitlementsUrl) {
              return _jsonResponse(<String, dynamic>{
                'entitlements_token': 'DUMMY_ENTITLEMENTS_TOKEN',
              });
            }
            if (url == RiotConstants.userInfoUrl) {
              return _jsonResponse(<String, dynamic>{'sub': 'DUMMY_PUUID'});
            }
            return _jsonResponse(
              <String, dynamic>{'errorCode': 'BAD_CLAIMS'},
              statusCode: 400,
            );
          },
        );

        await expectLater(
          env.container.read(storefrontControllerProvider.future),
          throwsA(isA<SessionExpiredFailure>()),
        );

        expect(env.storage.deleteAllCalls, 1);
        expect(env.cookieClears(), 1);
        expect(
          env.container.read(authControllerProvider).value,
          AuthStatus.sessionExpired,
        );
      },
    );

    test(
      '500 from pd host does NOT wipe session and keeps AuthController authenticated',
      () async {
        final env = await createWiredContainer(
          riotHandler: (options) async {
            final url = options.uri.toString();
            if (url == RiotConstants.entitlementsUrl) {
              return _jsonResponse(<String, dynamic>{
                'entitlements_token': 'DUMMY_ENTITLEMENTS_TOKEN',
              });
            }
            if (url == RiotConstants.userInfoUrl) {
              return _jsonResponse(<String, dynamic>{'sub': 'DUMMY_PUUID'});
            }
            return _jsonResponse(
              <String, dynamic>{'error': 'server_error'},
              statusCode: 500,
            );
          },
        );

        await expectLater(
          env.container.read(storefrontControllerProvider.future),
          throwsA(isA<ServerFailure>()),
        );

        expect(env.storage.deleteAllCalls, 0);
        expect(env.cookieClears(), 0);
        expect(
          env.container.read(authControllerProvider).value,
          AuthStatus.authenticated,
        );
      },
    );

    test(
      '400 INVALID_HEADERS (non-BAD_CLAIMS) from pd host does NOT wipe session',
      () async {
        final env = await createWiredContainer(
          riotHandler: (options) async {
            final url = options.uri.toString();
            if (url == RiotConstants.entitlementsUrl) {
              return _jsonResponse(<String, dynamic>{
                'entitlements_token': 'DUMMY_ENTITLEMENTS_TOKEN',
              });
            }
            if (url == RiotConstants.userInfoUrl) {
              return _jsonResponse(<String, dynamic>{'sub': 'DUMMY_PUUID'});
            }
            return _jsonResponse(
              <String, dynamic>{'errorCode': 'INVALID_HEADERS'},
              statusCode: 400,
            );
          },
        );

        await expectLater(
          env.container.read(storefrontControllerProvider.future),
          throwsA(isA<ServerFailure>()),
        );

        expect(env.storage.deleteAllCalls, 0);
        expect(env.cookieClears(), 0);
        expect(
          env.container.read(authControllerProvider).value,
          AuthStatus.authenticated,
        );
      },
    );

    test(
      'network error does NOT wipe session and keeps AuthController authenticated',
      () async {
        final env = await createWiredContainer(
          riotHandler: (options) async {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionTimeout,
            );
          },
        );

        await expectLater(
          env.container.read(storefrontControllerProvider.future),
          throwsA(isA<NetworkFailure>()),
        );

        expect(env.storage.deleteAllCalls, 0);
        expect(env.cookieClears(), 0);
        expect(
          env.container.read(authControllerProvider).value,
          AuthStatus.authenticated,
        );
      },
    );

    test(
      '401 from valorant-api.com does NOT wipe session and keeps AuthController authenticated',
      () async {
        final env = await createWiredContainer(
          riotHandler: (options) async {
            if (options.uri.toString() == RiotConstants.entitlementsUrl) {
              return _jsonResponse(<String, dynamic>{
                'entitlements_token': 'DUMMY_ENTITLEMENTS_TOKEN',
              });
            }
            return _jsonResponse(<String, dynamic>{'sub': 'DUMMY_PUUID'});
          },
          valorantHandler: (options) async {
            return _jsonResponse(
              <String, dynamic>{'error': 'unauthorized'},
              statusCode: 401,
            );
          },
        );

        await expectLater(
          env.container.read(storefrontControllerProvider.future),
          throwsA(isA<ServerFailure>()),
        );

        expect(env.storage.deleteAllCalls, 0);
        expect(env.cookieClears(), 0);
        expect(
          env.container.read(authControllerProvider).value,
          AuthStatus.authenticated,
        );
      },
    );

    test(
      'logout mid-fetch prevents stale response from writing entitlements_token/puuid or updating UI',
      () async {
        final entitlementsStarted = Completer<void>();
        final releaseOldRequests = Completer<void>();

        final env = await createWiredContainer(
          riotHandler: (options) async {
            final url = options.uri.toString();
            if (url == RiotConstants.entitlementsUrl) {
              entitlementsStarted.complete();
              await releaseOldRequests.future;
              return _jsonResponse(<String, dynamic>{
                'entitlements_token': 'STALE_ENTITLEMENTS_TOKEN',
              });
            }
            if (url == RiotConstants.userInfoUrl) {
              await releaseOldRequests.future;
              return _jsonResponse(<String, dynamic>{'sub': 'STALE_PUUID'});
            }
            return _jsonResponse(<String, dynamic>{
              'SkinsPanelLayout': <String, dynamic>{
                'SingleItemOffers': <String>['u1', 'u2', 'u3', 'u4'],
                'SingleItemOffersRemainingDurationInSeconds': 100,
              },
            });
          },
          valorantHandler: (options) async {
            if (options.uri.toString() == RiotConstants.valorantVersionUrl) {
              await releaseOldRequests.future;
              return _jsonResponse(<String, dynamic>{
                'data': <String, dynamic>{'riotClientVersion': 'v1'},
              });
            }
            return _jsonResponse(<String, dynamic>{'data': <Object>[]});
          },
        );

        final emittedStates = <AsyncValue<Object?>>[];
        final sub = env.container.listen(
          storefrontControllerProvider,
          (_, next) => emittedStates.add(next),
          fireImmediately: true,
        );
        addTearDown(sub.close);

        await entitlementsStarted.future;

        // User taps Logout while fetch is in flight.
        await env.container.read(authControllerProvider.notifier).logout();

        // Now stale network responses arrive.
        releaseOldRequests.complete();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(env.storage.writeEntitlementsCalls, 0);
        expect(env.storage.writePuuidCalls, 0);
        expect(await env.storage.readAccessToken(), isNull);
        expect(await env.storage.readEntitlementsToken(), isNull);
        expect(await env.storage.readPuuid(), isNull);
        expect(
          env.container.read(authControllerProvider).value,
          AuthStatus.unauthenticated,
        );
        expect(emittedStates.any((s) => s.hasValue), isFalse);
        expect(emittedStates.any((s) => s.hasError), isFalse);
      },
    );

    test(
      'logout and re-login with another account discards previous storefront state',
      () async {
        final env = await createWiredContainer(
          riotHandler: (options) async {
            final authHeader = options.headers['Authorization'] as String?;
            final isAccountB = authHeader == 'Bearer DUMMY_TOKEN_B';
            final url = options.uri.toString();

            if (url == RiotConstants.entitlementsUrl) {
              return _jsonResponse(<String, dynamic>{
                'entitlements_token': isAccountB ? 'ENT_B' : 'ENT_A',
              });
            }
            if (url == RiotConstants.userInfoUrl) {
              return _jsonResponse(<String, dynamic>{
                'sub': isAccountB ? 'PUUID_B' : 'PUUID_A',
              });
            }
            return _jsonResponse(<String, dynamic>{
              'SkinsPanelLayout': <String, dynamic>{
                'SingleItemOffers': <String>[
                  isAccountB ? 'skin-b' : 'skin-a',
                ],
                'SingleItemOffersRemainingDurationInSeconds': 100,
              },
            });
          },
          valorantHandler: (options) async {
            if (options.uri.toString() == RiotConstants.valorantVersionUrl) {
              return _jsonResponse(<String, dynamic>{
                'data': <String, dynamic>{'riotClientVersion': 'v1'},
              });
            }
            return _jsonResponse(<String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'uuid': 'skin-a',
                  'displayName': 'Account A Vandal',
                  'displayIcon': null,
                },
                <String, dynamic>{
                  'uuid': 'skin-b',
                  'displayName': 'Account B Phantom',
                  'displayIcon': null,
                },
              ],
            });
          },
        );

        final sub = env.container.listen(
          storefrontControllerProvider,
          (_, _) {},
          fireImmediately: true,
        );

        final storefrontA =
            await env.container.read(storefrontControllerProvider.future);
        expect(storefrontA.dailyOffers.single.displayName, 'Account A Vandal');

        await env.container.read(authControllerProvider.notifier).logout();
        // Mirrors AuthGate unmounting StorefrontPage on logout -> autoDispose clears state.
        sub.close();
        await Future<void>.delayed(Duration.zero);

        expect(
          env.container.read(storefrontControllerProvider).hasValue,
          isFalse,
        );
        expect(
          env.container.read(storefrontControllerProvider).hasError,
          isFalse,
        );

        await env.container
            .read(authControllerProvider.notifier)
            .completeLogin('DUMMY_TOKEN_B');

        final subB = env.container.listen(
          storefrontControllerProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subB.close);

        final storefrontB =
            await env.container.read(storefrontControllerProvider.future);
        expect(storefrontB.dailyOffers.single.displayName, 'Account B Phantom');
      },
    );

    test(
      'populates safe stage, HTTP statusCode, and sanitized errorCode on failure',
      () async {
        final env = await createWiredContainer(
          riotHandler: (options) async {
            final url = options.uri.toString();
            if (url == RiotConstants.entitlementsUrl) {
              return _jsonResponse(<String, dynamic>{
                'entitlements_token': 'DUMMY_ENTITLEMENTS_TOKEN',
              });
            }
            if (url == RiotConstants.userInfoUrl) {
              return _jsonResponse(<String, dynamic>{'sub': 'DUMMY_PUUID'});
            }
            return _jsonResponse(
              <String, dynamic>{'errorCode': 'INVALID_HEADERS'},
              statusCode: 400,
            );
          },
        );

        Object? caught;
        try {
          await env.container.read(storefrontControllerProvider.future);
        } on Object catch (e) {
          caught = e;
        }

        expect(caught, isA<ServerFailure>());
        final failure = caught! as ServerFailure;
        expect(failure.failureType, 'ServerFailure');
        expect(failure.stage, StorefrontFailureStage.storefront);
        expect(failure.statusCode, 400);
        expect(failure.errorCode, 'INVALID_HEADERS');
      },
    );
  });
}
