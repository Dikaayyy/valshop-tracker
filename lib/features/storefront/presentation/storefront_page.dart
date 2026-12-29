import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/entities/storefront.dart';
import 'storefront_providers.dart';
import 'widgets/reset_timer.dart';
import 'widgets/skin_card.dart';

class StorefrontPage extends ConsumerWidget {
  const StorefrontPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storefrontState = ref.watch(storefrontControllerProvider);
    final isLoading = storefrontState.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Valorant Store'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: isLoading
                ? null
                : () =>
                    ref.read(storefrontControllerProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: () =>
                ref.read(authControllerProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: storefrontState.when(
        skipLoadingOnRefresh: false,
        skipLoadingOnReload: false,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _StorefrontErrorView(
          error: error,
          onRetry: () =>
              ref.read(storefrontControllerProvider.notifier).refresh(),
          onReLogin: () =>
              ref.read(authControllerProvider.notifier).markSessionExpired(),
        ),
        data: (storefront) => _StorefrontContent(
          storefront: storefront,
          onRefresh: () =>
              ref.read(storefrontControllerProvider.notifier).refresh(),
        ),
      ),
    );
  }
}

class _StorefrontContent extends StatelessWidget {
  const _StorefrontContent({
    required this.storefront,
    required this.onRefresh,
  });

  final Storefront storefront;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final nightMarket = storefront.nightMarket;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Daily Store',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            ResetTimer(
              fetchedAt: storefront.fetchedAt,
              remainingDurationInSeconds:
                  storefront.dailyRemainingDurationInSeconds,
            ),
            const SizedBox(height: 12),
            _SkinGrid(items: storefront.dailyOffers),
            if (nightMarket != null) ...[
              const SizedBox(height: 24),
              Text(
                'Night Market',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 4),
              ResetTimer(
                fetchedAt: storefront.fetchedAt,
                remainingDurationInSeconds:
                    nightMarket.remainingDurationInSeconds,
              ),
              const SizedBox(height: 12),
              _SkinGrid(items: nightMarket.offers),
            ],
          ],
        ),
      ),
    );
  }
}

class _SkinGrid extends StatelessWidget {
  const _SkinGrid({required this.items});

  final List<StoreSkinItem> items;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, index) => SkinCard(item: items[index]),
    );
  }
}

class _StorefrontErrorView extends StatelessWidget {
  const _StorefrontErrorView({
    required this.error,
    required this.onRetry,
    required this.onReLogin,
  });

  final Object error;
  final VoidCallback onRetry;
  final VoidCallback onReLogin;

  @override
  Widget build(BuildContext context) {
    final isSessionExpired = error is SessionExpiredFailure;
    final failure = error is AppFailure ? error as AppFailure : null;
    final message = failure?.message ?? 'Gagal memuat data toko.';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSessionExpired ? Icons.lock_clock_outlined : Icons.error_outline,
              size: 40,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            if (isSessionExpired)
              FilledButton(
                onPressed: onReLogin,
                child: const Text('Login ulang'),
              )
            else
              FilledButton(
                onPressed: onRetry,
                child: const Text('Coba lagi'),
              ),
            if (kDebugMode && failure != null) ...[
              const SizedBox(height: 20),
              _DebugFailureDetails(failure: failure),
            ],
          ],
        ),
      ),
    );
  }
}

class _DebugFailureDetails extends StatelessWidget {
  const _DebugFailureDetails({required this.failure});

  final AppFailure failure;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Info Debug',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 4),
          Text('Jenis: ${failure.failureType}', style: textStyle),
          Text('Tahap: ${failure.stage?.label ?? '-'}', style: textStyle),
          Text(
            'HTTP: ${failure.statusCode?.toString() ?? '-'}',
            style: textStyle,
          ),
          if (failure.errorCode != null)
            Text('errorCode: ${failure.errorCode}', style: textStyle),
        ],
      ),
    );
  }
}
