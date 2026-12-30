import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/valorant_theme.dart';
import 'features/auth/presentation/auth_providers.dart';
import 'features/auth/presentation/login_webview_page.dart';
import 'features/storefront/presentation/storefront_page.dart';
import 'features/storefront/presentation/storefront_providers.dart';

void main() {
  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        if (kDebugMode) debugDummyNightMarketProvider.overrideWithValue(true),
      ],
      child: const ValshopTrackerApp(),
    ),
  );
}

class ValshopTrackerApp extends StatelessWidget {
  const ValshopTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Valorant Store Tracker',
      theme: ValorantTheme.dark(),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  Future<void> _openLogin(BuildContext context, WidgetRef ref) async {
    final token = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => const LoginWebViewPage(),
      ),
    );
    if (token != null && token.isNotEmpty) {
      await ref.read(authControllerProvider.notifier).completeLogin(token);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    return authState.when(
      loading: () => const Scaffold(
        backgroundColor: ValorantColors.voidBg,
        body: Center(
          child: SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      ),
      error: (_, _) => Scaffold(
        backgroundColor: ValorantColors.voidBg,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: _TacticalPanel(
                eyebrow: '// SESSION_CHECK_FAILED',
                title: 'Gagal memeriksa sesi',
                body: 'Gagal memeriksa status sesi.',
                buttonLabel: 'Coba lagi',
                onPressed: () => ref.invalidate(authControllerProvider),
              ),
            ),
          ),
        ),
      ),
      data: (status) {
        if (status == AuthStatus.authenticated) {
          return const StorefrontPage();
        }

        final isSessionExpired = status == AuthStatus.sessionExpired;
        if (isSessionExpired) {
          return _SessionExpiredScreen(
            onReLogin: () => _openLogin(context, ref),
          );
        }

        return _WelcomeLoginScreen(
          onLogin: () => _openLogin(context, ref),
        );
      },
    );
  }
}

class _WelcomeLoginScreen extends StatelessWidget {
  const _WelcomeLoginScreen({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ValorantColors.voidBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  ValorantColors.voidBg,
                  ValorantColors.navy,
                  ValorantColors.voidBg,
                ],
              ),
            ),
          ),
          const CustomPaint(painter: TacticalBackdropPainter()),
          Positioned(
            left: 16,
            top: 96,
            child: IgnorePointer(
              child: Text(
                'STORE',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.04),
                  fontSize: 96,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 8,
                  height: 1,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'AP_SHARD // CLIENT-SIDE',
                        style: TextStyle(
                          color: ValorantColors.muted,
                          fontFamily: 'monospace',
                          fontSize: 10,
                          letterSpacing: 1.5,
                        ),
                      ),
                      CornerTick(size: 12, color: ValorantColors.hairlineStrong),
                    ],
                  ),
                  const Spacer(),
                  const Center(child: ValorantLogoMark(size: 40)),
                  const SizedBox(height: 16),
                  const Text(
                    'VALORANT',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ValorantColors.bone,
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 6,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'STORE TRACKER',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ValorantColors.red,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 5,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Container(
                      width: 120,
                      height: 1,
                      color: ValorantColors.hairline,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Pantau Daily Store & Night Market langsung di perangkat Anda tanpa backend.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ValorantColors.bone,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'KEYSTORE ENCRYPTED  //  DIRECT RIOT AUTH',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ValorantColors.muted,
                      fontFamily: 'monospace',
                      fontSize: 10,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const Spacer(),
                  ValorantButton(
                    label: 'Login',
                    onPressed: onLogin,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Unofficial app — tidak berafiliasi dengan Riot Games.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ValorantColors.muted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionExpiredScreen extends StatelessWidget {
  const _SessionExpiredScreen({required this.onReLogin});

  final VoidCallback onReLogin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ValorantColors.voidBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(
            painter: TacticalBackdropPainter(accentOpacity: 0.14),
          ),
          Positioned(
            left: -8,
            top: 96,
            child: IgnorePointer(
              child: Text(
                '401',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.04),
                  fontSize: 112,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 6,
                  height: 1,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'AUTH // SESSION_EXPIRED',
                        style: TextStyle(
                          color: ValorantColors.red,
                          fontFamily: 'monospace',
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _TacticalPanel(
                    icon: Icons.lock_clock_outlined,
                    eyebrow: '// TOKEN EXPIRED',
                    title: 'Sesi berakhir',
                    body: 'Silakan login ulang untuk melihat toko Anda.',
                    buttonLabel: 'Login ulang',
                    onPressed: onReLogin,
                  ),
                  const Spacer(),
                  const Text(
                    'SESSIONWIPER // KEYSTORE & COOKIES CLEARED',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ValorantColors.muted,
                      fontFamily: 'monospace',
                      fontSize: 10,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TacticalPanel extends StatelessWidget {
  const _TacticalPanel({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.buttonLabel,
    required this.onPressed,
    this.icon,
  });

  final String eyebrow;
  final String title;
  final String body;
  final String buttonLabel;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: ValorantColors.navy,
            border: Border.all(color: ValorantColors.hairline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: ValorantColors.surface,
                    border: Border.all(color: ValorantColors.redHairline),
                  ),
                  child: Icon(icon, size: 26, color: ValorantColors.red),
                ),
                const SizedBox(height: 16),
              ],
              Text(
                eyebrow,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ValorantColors.red,
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ValorantColors.bone,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ValorantColors.muted,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              ValorantButton(label: buttonLabel, onPressed: onPressed),
            ],
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          child: Container(width: 72, height: 3, color: ValorantColors.red),
        ),
      ],
    );
  }
}
