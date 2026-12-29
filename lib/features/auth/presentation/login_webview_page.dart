import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../../core/constants/riot_constants.dart';
import '../../../core/theme/valorant_theme.dart';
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
      backgroundColor: ValorantColors.navy,
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text(
          'RIOT SIGN IN',
          style: TextStyle(
            color: ValorantColors.bone,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.2,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: ValorantColors.surface,
                  border: Border.all(color: ValorantColors.redHairline),
                ),
                child: const Icon(
                  Icons.lock_outline,
                  size: 16,
                  color: ValorantColors.red,
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: _progress < 100 && !_hasLoadError
              ? LinearProgressIndicator(
                  minHeight: 2,
                  value: _progress > 0 ? _progress / 100 : null,
                )
              : Container(height: 1, color: ValorantColors.hairline),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              color: ValorantColors.voidBg,
              border: Border(
                bottom: BorderSide(color: ValorantColors.hairline),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 12,
                  color: ValorantColors.tealOk,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'https://auth.riotgames.com',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ValorantColors.bone,
                      fontFamily: 'monospace',
                      fontSize: 11,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (kDebugMode && _lastBlockedDebugHost != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: ValorantColors.redSurface,
                border: Border.all(color: ValorantColors.redHairline),
              ),
              child: Row(
                children: [
                  const Icon(Icons.block, size: 14, color: ValorantColors.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Host diblokir: $_lastBlockedDebugHost',
                      style: const TextStyle(
                        color: ValorantColors.bone,
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _hasLoadError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Stack(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: ValorantColors.voidBg,
                              border: Border.all(
                                color: ValorantColors.hairline,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  '// CONNECTION_ABORTED',
                                  style: TextStyle(
                                    color: ValorantColors.red,
                                    fontFamily: 'monospace',
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.8,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Gagal memuat halaman login. Periksa koneksi internet.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: ValorantColors.bone,
                                    fontSize: 14,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                ValorantButton(
                                  label: 'Coba lagi',
                                  onPressed: _reloadAuthorizePage,
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            left: 0,
                            top: 0,
                            child: Container(
                              width: 72,
                              height: 3,
                              color: ValorantColors.red,
                            ),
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
