import 'package:webview_flutter/webview_flutter.dart';

import 'secure_token_storage.dart';

class SessionWiper {
  SessionWiper({
    required this._secureStorage,
    Future<bool> Function()? clearWebViewCookies,
  }) : _clearWebViewCookies = clearWebViewCookies ?? _defaultClearCookies;

  final SecureTokenStorage _secureStorage;
  final Future<bool> Function() _clearWebViewCookies;
  int _wipeEpoch = 0;

  int get wipeEpoch => _wipeEpoch;

  static Future<bool> _defaultClearCookies() {
    return WebViewCookieManager().clearCookies();
  }

  Future<void> wipeSession() async {
    _wipeEpoch++;
    try {
      await _secureStorage.deleteAll();
    } finally {
      await _clearWebViewCookies();
    }
  }
}
