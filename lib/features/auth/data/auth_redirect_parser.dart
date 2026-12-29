import '../../../core/constants/riot_constants.dart';

abstract final class AuthRedirectParser {
  static String? extractAccessToken(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return null;
    }

    if (uri.scheme.toLowerCase() != RiotConstants.allowedScheme) {
      return null;
    }

    if (uri.host.toLowerCase() != RiotConstants.redirectHost) {
      return null;
    }

    if (uri.path != RiotConstants.redirectPath) {
      return null;
    }

    if (uri.fragment.isEmpty) {
      return null;
    }

    final Map<String, String> fragmentParams;
    try {
      fragmentParams = Uri.splitQueryString(uri.fragment);
    } on FormatException {
      return null;
    }

    final token = fragmentParams[RiotConstants.accessTokenFragmentKey];
    if (token == null || token.trim().isEmpty) {
      return null;
    }

    return token;
  }

  static bool isNavigationAllowed(
    String url, {
    required bool isMainFrame,
  }) {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return false;
    }

    if (uri.scheme.toLowerCase() != RiotConstants.allowedScheme) {
      return false;
    }

    if (uri.host.isEmpty) {
      return false;
    }

    if (!isMainFrame) {
      return true;
    }

    return _isExactAllowedMainFrameHost(uri.host);
  }

  static String extractHostForDebug(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) {
      return '(host tidak valid)';
    }
    return uri.host;
  }

  static bool _isExactAllowedMainFrameHost(String host) {
    final normalized = host.toLowerCase();
    for (final allowedHost in RiotConstants.allowedNavigationHosts) {
      if (normalized == allowedHost) {
        return true;
      }
    }
    return false;
  }
}
