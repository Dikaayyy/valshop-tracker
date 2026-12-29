abstract final class RiotConstants {
  static const String region = 'ap';

  static const String allowedScheme = 'https';

  static const String authHost = 'auth.riotgames.com';
  static const String authenticateHost = 'authenticate.riotgames.com';
  static const String redirectHost = 'playvalorant.com';
  static const String redirectPath = '/opt_in';
  static const String entitlementsHost = 'entitlements.auth.riotgames.com';
  static const String pdHost = 'pd.$region.a.pvp.net';
  static const String valorantApiHost = 'valorant-api.com';

  static const Set<String> allowedNavigationHosts = <String>{
    authHost,
    authenticateHost,
    redirectHost,
  };

  static const Set<String> riotSessionInvalidationHosts = <String>{
    authHost,
    entitlementsHost,
    pdHost,
  };

  static const String authorizeUrl =
      'https://auth.riotgames.com/authorize'
      '?redirect_uri=https%3A%2F%2Fplayvalorant.com%2Fopt_in'
      '&client_id=play-valorant-web-prod'
      '&response_type=token%20id_token'
      '&nonce=1'
      '&scope=account%20openid';

  static const String redirectUrlPrefix = 'https://playvalorant.com/opt_in';
  static const String accessTokenFragmentKey = 'access_token';

  static const String entitlementsUrl =
      'https://entitlements.auth.riotgames.com/api/token/v1';
  static const String userInfoUrl = 'https://auth.riotgames.com/userinfo';
  static const String pdBaseUrl = 'https://pd.$region.a.pvp.net';

  static String storefrontUrl(String puuid) =>
      '$pdBaseUrl/store/v3/storefront/$puuid';

  static const String valorantApiBaseUrl = 'https://valorant-api.com';
  static const String valorantVersionUrl =
      'https://valorant-api.com/v1/version';
  static const String valorantSkinLevelsUrl =
      'https://valorant-api.com/v1/weapons/skinlevels';
  static const String valorantWeaponsUrl =
      'https://valorant-api.com/v1/weapons';
  static const String valorantContentTiersUrl =
      'https://valorant-api.com/v1/contenttiers';

  static const String valorantPointsCurrencyId =
      '85ad13f7-3d1b-5128-9eb2-7cd8ee0b5741';

  static const String headerAuthorization = 'Authorization';
  static const String headerEntitlementsJwt = 'X-Riot-Entitlements-JWT';
  static const String headerClientVersion = 'X-Riot-ClientVersion';
  static const String headerClientPlatform = 'X-Riot-ClientPlatform';
  static const String headerContentType = 'Content-Type';
  static const String contentTypeJson = 'application/json';

  static const String clientPlatformJson =
      '{"platformType":"PC","platformOS":"Windows",'
      '"platformOSVersion":"10.0.19042.1.256.64bit",'
      '"platformChipset":"Unknown"}';

  static const String badClaimsErrorCode = 'BAD_CLAIMS';

  static const bool sanitizeWebViewUserAgent = true;
  static const List<String> webViewUserAgentStripTokens = <String>[
    '; wv',
    'Version/4.0 ',
  ];

  static const String storageKeyAccessToken = 'riot_access_token';
  static const String storageKeyEntitlementsToken = 'riot_entitlements_token';
  static const String storageKeyPuuid = 'riot_puuid';

  static const String skinLevelsCacheFileName = 'skinlevels_cache.json';
  static const String skinTiersCacheFileName = 'skintiers_v2_cache.json';
}
