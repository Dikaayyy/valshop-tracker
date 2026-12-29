import 'package:flutter_test/flutter_test.dart';
import 'package:valshop_tracker/core/storage/secure_token_storage.dart';
import 'package:valshop_tracker/core/storage/session_wiper.dart';
import 'package:valshop_tracker/features/auth/data/auth_redirect_parser.dart';
import 'package:valshop_tracker/features/auth/data/auth_repository_impl.dart';

class _FakeSecureTokenStorage implements SecureTokenStorage {
  final Map<String, String> _values = <String, String>{};
  int deleteAllCalls = 0;
  bool throwOnDeleteAll = false;

  @override
  Future<void> deleteAll() async {
    deleteAllCalls++;
    if (throwOnDeleteAll) {
      throw StateError('storage error');
    }
    _values.clear();
  }

  @override
  Future<String?> readAccessToken() async => _values['access_token'];

  @override
  Future<String?> readEntitlementsToken() async => _values['entitlements'];

  @override
  Future<String?> readPuuid() async => _values['puuid'];

  @override
  Future<void> writeAccessToken(String token) async {
    _values['access_token'] = token;
  }

  @override
  Future<void> writeEntitlementsToken(String token) async {
    _values['entitlements'] = token;
  }

  @override
  Future<void> writePuuid(String puuid) async {
    _values['puuid'] = puuid;
  }
}

void main() {
  group('AuthRedirectParser.extractAccessToken', () {
    test('extracts access_token from valid https redirect fragment', () {
      const url =
          'https://playvalorant.com/opt_in#access_token=DUMMY_TOKEN&scope=openid&token_type=Bearer&expires_in=3600';

      final token = AuthRedirectParser.extractAccessToken(url);

      expect(token, 'DUMMY_TOKEN');
    });

    test('returns null when fragment does not contain access_token', () {
      const url =
          'https://playvalorant.com/opt_in#scope=openid&token_type=Bearer';

      final token = AuthRedirectParser.extractAccessToken(url);

      expect(token, isNull);
    });

    test('rejects spoofed host playvalorant.com.evil.example', () {
      const url =
          'https://playvalorant.com.evil.example/opt_in#access_token=DUMMY_TOKEN';

      final token = AuthRedirectParser.extractAccessToken(url);

      expect(token, isNull);
    });

    test('rejects insecure http scheme', () {
      const url =
          'http://playvalorant.com/opt_in#access_token=DUMMY_TOKEN';

      final token = AuthRedirectParser.extractAccessToken(url);

      expect(token, isNull);
    });

    test('rejects access_token passed in query instead of fragment', () {
      const url =
          'https://playvalorant.com/opt_in?access_token=DUMMY_TOKEN';

      final token = AuthRedirectParser.extractAccessToken(url);

      expect(token, isNull);
    });
  });

  group('AuthRedirectParser.isNavigationAllowed', () {
    test('allows exact allowlisted https hosts on main frame', () {
      expect(
        AuthRedirectParser.isNavigationAllowed(
          'https://auth.riotgames.com/authorize',
          isMainFrame: true,
        ),
        isTrue,
      );
      expect(
        AuthRedirectParser.isNavigationAllowed(
          'https://authenticate.riotgames.com/login',
          isMainFrame: true,
        ),
        isTrue,
      );
      expect(
        AuthRedirectParser.isNavigationAllowed(
          'https://playvalorant.com/opt_in',
          isMainFrame: true,
        ),
        isTrue,
      );
    });

    test('blocks non-allowlisted hosts on main frame', () {
      expect(
        AuthRedirectParser.isNavigationAllowed(
          'https://playvalorant.com.evil.example/opt_in',
          isMainFrame: true,
        ),
        isFalse,
      );
      expect(
        AuthRedirectParser.isNavigationAllowed(
          'https://evil-auth.riotgames.com/authorize',
          isMainFrame: true,
        ),
        isFalse,
      );
      expect(
        AuthRedirectParser.isNavigationAllowed(
          'https://accounts.google.com/o/oauth2/auth',
          isMainFrame: true,
        ),
        isFalse,
      );
    });

    test('blocks http scheme on both main frame and sub-frame', () {
      expect(
        AuthRedirectParser.isNavigationAllowed(
          'http://auth.riotgames.com/authorize',
          isMainFrame: true,
        ),
        isFalse,
      );
      expect(
        AuthRedirectParser.isNavigationAllowed(
          'http://hcaptcha.com/challenge',
          isMainFrame: false,
        ),
        isFalse,
      );
    });

    test('allows https sub-frames such as hCaptcha', () {
      expect(
        AuthRedirectParser.isNavigationAllowed(
          'https://newassets.hcaptcha.com/captcha/v1/frame.html',
          isMainFrame: false,
        ),
        isTrue,
      );
    });
  });

  group('AuthRedirectParser.extractHostForDebug', () {
    test('returns only the host without path, query, or fragment', () {
      const url =
          'https://accounts.google.com/o/oauth2/auth?client_id=123#access_token=DUMMY_TOKEN';

      expect(
        AuthRedirectParser.extractHostForDebug(url),
        'accounts.google.com',
      );
    });
  });

  group('SessionWiper & AuthRepositoryImpl.logout', () {
    test('logout calls deleteAll and clearCookies', () async {
      final storage = _FakeSecureTokenStorage();
      await storage.writeAccessToken('DUMMY_TOKEN');
      var clearCookiesCalls = 0;

      final wiper = SessionWiper(
        secureStorage: storage,
        clearWebViewCookies: () async {
          clearCookiesCalls++;
          return true;
        },
      );
      final repo = AuthRepositoryImpl(
        secureStorage: storage,
        sessionWiper: wiper,
      );

      await repo.logout();

      expect(storage.deleteAllCalls, 1);
      expect(clearCookiesCalls, 1);
      expect(await repo.hasActiveSession(), isFalse);
    });

    test('clearCookies still runs in finally when deleteAll throws', () async {
      final storage = _FakeSecureTokenStorage()..throwOnDeleteAll = true;
      var clearCookiesCalls = 0;

      final wiper = SessionWiper(
        secureStorage: storage,
        clearWebViewCookies: () async {
          clearCookiesCalls++;
          return true;
        },
      );

      await expectLater(wiper.wipeSession(), throwsStateError);
      expect(storage.deleteAllCalls, 1);
      expect(clearCookiesCalls, 1);
    });
  });
}
