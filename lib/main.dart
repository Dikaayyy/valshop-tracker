import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/presentation/auth_providers.dart';
import 'features/auth/presentation/login_webview_page.dart';
import 'features/storefront/presentation/storefront_page.dart';

void main() {
  runApp(
    ProviderScope(
      retry: (_, _) => null,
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
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF4655),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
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
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Gagal memeriksa status sesi.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.invalidate(authControllerProvider),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (status) {
        if (status == AuthStatus.authenticated) {
          return const StorefrontPage();
        }

        final isSessionExpired = status == AuthStatus.sessionExpired;

        return Scaffold(
          appBar: AppBar(title: const Text('Valorant Store Tracker')),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isSessionExpired) ...[
                    Icon(
                      Icons.lock_clock_outlined,
                      size: 40,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Sesi berakhir',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Silakan login ulang untuk melihat toko Anda.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                  ],
                  FilledButton(
                    onPressed: () => _openLogin(context, ref),
                    child: Text(isSessionExpired ? 'Login ulang' : 'Login'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
