import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/theme/valorant_theme.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/entities/storefront.dart';
import 'storefront_providers.dart';
import 'widgets/reset_timer.dart';
import 'widgets/skin_card.dart';

class StorefrontPage extends ConsumerStatefulWidget {
  const StorefrontPage({super.key});

  @override
  ConsumerState<StorefrontPage> createState() => _StorefrontPageState();
}

class _StorefrontPageState extends ConsumerState<StorefrontPage> {
  bool _revealAllNightMarket = false;

  Future<void> _confirmAndLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xC9060A0E),
      builder: (_) => const _LogoutConfirmDialog(),
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  Future<void> _confirmRevealAllNightMarket() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xC9060A0E),
      builder: (_) => const _RevealNightMarketConfirmDialog(),
    );
    if (confirmed == true && mounted) {
      setState(() {
        _revealAllNightMarket = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final storefrontState = ref.watch(storefrontControllerProvider);
    final isLoading = storefrontState.isLoading;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: [
            ValorantLogoMark(size: 18),
            SizedBox(width: 10),
            Text(
              'STORE',
              style: TextStyle(
                color: ValorantColors.bone,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.6,
              ),
            ),
          ],
        ),
        actions: [
          ValorantIconButton(
            tooltip: 'Refresh',
            icon: Icons.refresh,
            onPressed: isLoading
                ? null
                : () =>
                    ref.read(storefrontControllerProvider.notifier).refresh(),
          ),
          const SizedBox(width: 8),
          ValorantIconButton(
            tooltip: 'Logout',
            icon: Icons.logout,
            onPressed: _confirmAndLogout,
          ),
          const SizedBox(width: 16),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: isLoading
              ? const LinearProgressIndicator(minHeight: 2)
              : Stack(
                  children: [
                    Container(height: 1, color: ValorantColors.hairline),
                    Container(
                      width: 56,
                      height: 2,
                      color: ValorantColors.red,
                    ),
                  ],
                ),
        ),
      ),
      body: storefrontState.when(
        skipLoadingOnRefresh: false,
        skipLoadingOnReload: false,
        loading: () => const _StorefrontLoadingView(),
        error: (error, _) => _StorefrontErrorView(
          error: error,
          onRetry: () =>
              ref.read(storefrontControllerProvider.notifier).refresh(),
          onReLogin: () =>
              ref.read(authControllerProvider.notifier).markSessionExpired(),
        ),
        data: (storefront) => _StorefrontContent(
          storefront: storefront,
          revealAllNightMarket: _revealAllNightMarket,
          onRevealAllNightMarket: _confirmRevealAllNightMarket,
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
    required this.revealAllNightMarket,
    required this.onRevealAllNightMarket,
    required this.onRefresh,
  });

  final Storefront storefront;
  final bool revealAllNightMarket;
  final VoidCallback onRevealAllNightMarket;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final nightMarket = storefront.nightMarket;
    final hasHiddenNightMarket = nightMarket != null &&
        !revealAllNightMarket &&
        nightMarket.offers.any((offer) => !offer.isSeen);

    return RefreshIndicator(
      color: ValorantColors.red,
      backgroundColor: ValorantColors.voidBg,
      onRefresh: onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHeader(
              eyebrow: '// DAILY ROTATION · AP SHARD',
              title: 'Daily Store',
              timer: ResetTimer(
                fetchedAt: storefront.fetchedAt,
                remainingDurationInSeconds:
                    storefront.dailyRemainingDurationInSeconds,
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < storefront.dailyOffers.length; i++) ...[
              SkinCard(
                item: storefront.dailyOffers[i],
                slotNumber: i + 1,
              ),
              if (i != storefront.dailyOffers.length - 1)
                const SizedBox(height: 10),
            ],
            if (nightMarket != null) ...[
              const SizedBox(height: 28),
              _SectionHeader(
                eyebrow: '// BONUS EVENT · LIMITED ROTATION',
                title: 'Night Market',
                timer: ResetTimer(
                  fetchedAt: storefront.fetchedAt,
                  remainingDurationInSeconds:
                      nightMarket.remainingDurationInSeconds,
                ),
              ),
              if (hasHiddenNightMarket) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: OutlinedButton.icon(
                    onPressed: onRevealAllNightMarket,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ValorantColors.bone,
                      side: const BorderSide(color: ValorantColors.hairlineStrong),
                      shape: const RoundedRectangleBorder(),
                    ),
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text(
                      'Tampilkan semua',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: nightMarket.offers.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.78,
                ),
                itemBuilder: (context, index) => NightMarketCard(
                  item: nightMarket.offers[index],
                  slotNumber: index + 1,
                  forceReveal: revealAllNightMarket,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.eyebrow,
    required this.title,
    required this.timer,
  });

  final String eyebrow;
  final String title;
  final Widget timer;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: const TextStyle(
            color: ValorantColors.red,
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: const TextStyle(
            color: ValorantColors.bone,
            fontSize: 28,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 8),
        timer,
        const SizedBox(height: 10),
        const TacticalRule(),
      ],
    );
  }
}

class _StorefrontLoadingView extends StatefulWidget {
  const _StorefrontLoadingView();

  @override
  State<_StorefrontLoadingView> createState() => _StorefrontLoadingViewState();
}

class _StorefrontLoadingViewState extends State<_StorefrontLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '// FETCHING STOREFRONT',
            style: TextStyle(
              color: ValorantColors.red,
              fontFamily: 'monospace',
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.8,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Daily Store',
            style: TextStyle(
              color: ValorantColors.bone,
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 14),
          const TacticalRule(),
          const SizedBox(height: 14),
          Expanded(
            child: AnimatedBuilder(
              animation: _shimmerController,
              builder: (context, _) {
                final progress = _shimmerController.value;
                return ListView.separated(
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 4,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) => _SkeletonSkinBanner(
                    slotNumber: index + 1,
                    progress: (progress + index * 0.12) % 1.0,
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ValorantColors.voidBg,
              border: Border.all(color: ValorantColors.hairline),
            ),
            child: const Text(
              'SYNCING CATALOG...',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: ValorantColors.red,
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonSkinBanner extends StatelessWidget {
  const _SkeletonSkinBanner({
    required this.slotNumber,
    required this.progress,
  });

  final int slotNumber;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final slide = -1.4 + (progress * 2.8);
    final slotLabel = slotNumber.toString().padLeft(2, '0');

    return SizedBox(
      height: 122,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                color: ValorantColors.voidBg,
                border: Border.fromBorderSide(
                  BorderSide(color: ValorantColors.hairline),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(slide - 0.6, -0.35),
                  end: Alignment(slide + 0.6, 0.35),
                  colors: [
                    Colors.transparent,
                    Colors.white.withValues(alpha: 0.05),
                    ValorantColors.red.withValues(alpha: 0.05),
                    Colors.white.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 3,
                color: ValorantColors.hairlineStrong.withValues(alpha: 0.35),
              ),
            ),
            const Positioned(
              right: 8,
              top: 8,
              child: CornerTick(size: 10, color: ValorantColors.hairline),
            ),
            Positioned(
              left: 14,
              top: 10,
              child: Text(
                slotLabel,
                style: TextStyle(
                  color: ValorantColors.muted.withValues(alpha: 0.35),
                  fontFamily: 'monospace',
                  fontSize: 10,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            Positioned(
              left: 104,
              right: 28,
              top: 22,
              child: Container(
                height: 36,
                color: Colors.white.withValues(alpha: 0.045),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 78,
                          height: 8,
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: 148,
                          height: 14,
                          color: Colors.white.withValues(alpha: 0.09),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 64,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      border: Border.all(color: ValorantColors.hairline),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: ValorantColors.voidBg,
                    border: Border.all(color: ValorantColors.hairline),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isSessionExpired
                            ? Icons.lock_clock_outlined
                            : Icons.error_outline,
                        size: 36,
                        color: ValorantColors.red,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isSessionExpired
                            ? '// SESSION_EXPIRED'
                            : '// STOREFRONT_FAILURE',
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
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: ValorantColors.bone,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ValorantButton(
                        label: isSessionExpired ? 'Login ulang' : 'Coba lagi',
                        onPressed: isSessionExpired ? onReLogin : onRetry,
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
            if (kDebugMode && failure != null) ...[
              const SizedBox(height: 16),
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
    const textStyle = TextStyle(
      color: ValorantColors.bone,
      fontFamily: 'monospace',
      fontSize: 11,
      height: 1.55,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ValorantColors.voidBg,
        border: Border.all(color: ValorantColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Info Debug',
            style: TextStyle(
              color: ValorantColors.red,
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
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

class _LogoutConfirmDialog extends StatelessWidget {
  const _LogoutConfirmDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: const RoundedRectangleBorder(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: ValorantColors.navy,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: ValorantColors.surface,
                        border: Border.all(color: ValorantColors.redHairline),
                      ),
                      child: const Icon(
                        Icons.logout,
                        size: 20,
                        color: ValorantColors.red,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '// CONFIRM_LOGOUT',
                      style: TextStyle(
                        color: ValorantColors.red,
                        fontFamily: 'monospace',
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'KELUAR DARI AKUN?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ValorantColors.bone,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Token di Keystore dan cookie WebView akan dihapus. Kamu perlu login ulang untuk melihat toko.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ValorantColors.muted,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(height: 1, color: ValorantColors.hairline),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: ValorantColors.surface,
                            shape: const RoundedRectangleBorder(
                              side: BorderSide(color: Color(0x38FFFFFF)),
                            ),
                            child: InkWell(
                              onTap: () => Navigator.of(context).pop(false),
                              child: const SizedBox(
                                height: 48,
                                child: Center(
                                  child: Text(
                                    'BATAL',
                                    style: TextStyle(
                                      color: ValorantColors.bone,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ValorantButton(
                            label: 'LOGOUT',
                            onPressed: () => Navigator.of(context).pop(true),
                          ),
                        ),
                      ],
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
              const Positioned(
                right: 8,
                top: 8,
                child: CornerTick(size: 12, color: ValorantColors.red),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'TAP OUTSIDE TO CANCEL',
            style: TextStyle(
              color: ValorantColors.muted,
              fontFamily: 'monospace',
              fontSize: 10,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _RevealNightMarketConfirmDialog extends StatelessWidget {
  const _RevealNightMarketConfirmDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: const RoundedRectangleBorder(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: ValorantColors.navy,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: ValorantColors.surface,
                        border: Border.all(color: ValorantColors.redHairline),
                      ),
                      child: const Icon(
                        Icons.visibility_outlined,
                        size: 20,
                        color: ValorantColors.red,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '// REVEAL_NIGHT_MARKET',
                      style: TextStyle(
                        color: ValorantColors.red,
                        fontFamily: 'monospace',
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'TAMPILKAN SEMUA?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ValorantColors.bone,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Kartu Night Market yang belum dibuka akan ditampilkan hanya di aplikasi ini sampai aplikasi ditutup. Status di dalam game tidak diubah.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ValorantColors.muted,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(height: 1, color: ValorantColors.hairline),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: ValorantColors.surface,
                            shape: const RoundedRectangleBorder(
                              side: BorderSide(color: Color(0x38FFFFFF)),
                            ),
                            child: InkWell(
                              onTap: () => Navigator.of(context).pop(false),
                              child: const SizedBox(
                                height: 48,
                                child: Center(
                                  child: Text(
                                    'BATAL',
                                    style: TextStyle(
                                      color: ValorantColors.bone,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ValorantButton(
                            label: 'TAMPILKAN',
                            onPressed: () => Navigator.of(context).pop(true),
                          ),
                        ),
                      ],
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
              const Positioned(
                right: 8,
                top: 8,
                child: CornerTick(size: 12, color: ValorantColors.red),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'TAP OUTSIDE TO CANCEL',
            style: TextStyle(
              color: ValorantColors.muted,
              fontFamily: 'monospace',
              fontSize: 10,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
