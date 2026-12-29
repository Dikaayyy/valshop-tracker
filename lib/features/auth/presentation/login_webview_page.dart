import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../../core/constants/riot_constants.dart';
import '../data/auth_redirect_parser.dart';

class LoginWebViewPage extends StatefulWidget {
  const LoginWebViewPage({super.key});

  @override
  State<LoginWebViewPage> createState() => _LoginWebViewPageState();
}

class _LoginWebViewPageState extends State<LoginWebViewPage> {
  late final WebViewController _controller;

  bool _isConfigured = false;
  bool _tokenCaptured = false;
  int _progress = 0;
  bool _hasLoadError = false;
  String? _lastBlockedDebugHost;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController();
    _configureAndLoad();
  }

  Future<void> _configureAndLoad() async {
    final platformController = _controller.platform;
    if (platformController is AndroidWebViewController) {
      await platformController.setAllowFileAccess(false);
    }

    await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);

    if (RiotConstants.sanitizeWebViewUserAgent) {
      final defaultUserAgent = await _controller.getUserAgent();
      if (defaultUserAgent != null && defaultUserAgent.isNotEmpty) {
        await _controller.setUserAgent(_cleanUserAgent(defaultUserAgent));
      }
    }

    await _controller.setNavigationDelegate(
      NavigationDelegate(
        onProgress: (int progress) {
          if (!mounted) return;
          setState(() {
            _progress = progress;
          });
        },
        onNavigationRequest: _handleNavigationRequest,
        onUrlChange: (UrlChange change) {
          final url = change.url;
          if (url == null || _tokenCaptured) return;
          final token = AuthRedirectParser.extractAccessToken(url);
          if (token != null) {
            _completeWithToken(token);
          }
        },
        onWebResourceError: (WebResourceError error) {
          if (error.isForMainFrame != true || !mounted) return;
          setState(() {
            _hasLoadError = true;
          });
        },
      ),
    );

    if (!mounted) return;
    setState(() {
      _isConfigured = true;
    });

    await _controller.loadRequest(Uri.parse(RiotConstants.authorizeUrl));
  }

  NavigationDecision _handleNavigationRequest(NavigationRequest request) {
    if (_tokenCaptured) {
      return NavigationDecision.prevent;
    }

    if (request.isMainFrame) {
      final token = AuthRedirectParser.extractAccessToken(request.url);
      if (token != null) {
        _completeWithToken(token);
        return NavigationDecision.prevent;
      }
    }

    final allowed = AuthRedirectParser.isNavigationAllowed(
      request.url,
      isMainFrame: request.isMainFrame,
    );

    if (!allowed) {
      if (kDebugMode && request.isMainFrame && mounted) {
        final blockedHost = AuthRedirectParser.extractHostForDebug(request.url);
        setState(() {
          _lastBlockedDebugHost = blockedHost;
        });
      }
      return NavigationDecision.prevent;
    }

    return NavigationDecision.navigate;
  }

  void _completeWithToken(String token) {
    if (_tokenCaptured) return;
    _tokenCaptured = true;
    if (mounted) {
      Navigator.of(context).pop<String>(token);
    }
  }

  Future<void> _reloadAuthorizePage() async {
    setState(() {
      _hasLoadError = false;
      _lastBlockedDebugHost = null;
      _progress = 0;
    });
    await _controller.loadRequest(Uri.parse(RiotConstants.authorizeUrl));
  }

  String _cleanUserAgent(String rawUserAgent) {
    var cleaned = rawUserAgent;
    for (final marker in RiotConstants.webViewUserAgentStripTokens) {
      cleaned = cleaned.replaceAll(marker, '');
    }
    return cleaned.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Login Riot'),
      ),
      body: Column(
        children: [
          if (_progress < 100 && !_hasLoadError)
            LinearProgressIndicator(
              value: _progress > 0 ? _progress / 100 : null,
            ),
          if (kDebugMode && _lastBlockedDebugHost != null)
            Material(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.block,
                      size: 16,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Host diblokir: $_lastBlockedDebugHost',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: _hasLoadError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Gagal memuat halaman login. Periksa koneksi internet.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _reloadAuthorizePage,
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : !_isConfigured
                    ? const Center(child: CircularProgressIndicator())
                    : WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }
}
