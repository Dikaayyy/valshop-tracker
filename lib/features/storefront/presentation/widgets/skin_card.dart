import 'package:flutter/material.dart';

import '../../../../core/theme/valorant_theme.dart';
import '../../domain/entities/storefront.dart';

Color _parseTierColor(String? hex) {
  if (hex == null || hex.isEmpty) {
    return ValorantColors.red;
  }
  final cleaned = hex.replaceFirst('#', '');
  if (cleaned.length != 6) {
    return ValorantColors.red;
  }
  final value = int.tryParse('FF$cleaned', radix: 16);
  return value == null ? ValorantColors.red : Color(value);
}

String _formatVp(int amount) {
  final raw = amount.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    final posFromRight = raw.length - i;
    buffer.write(raw[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buffer.write(',');
    }
  }
  return buffer.toString();
}

const List<String> _knownWeapons = <String>[
  'OPERATOR',
  'GUARDIAN',
  'PHANTOM',
  'BULLDOG',
  'SPECTRE',
  'STINGER',
  'MARSHAL',
  'SHERIFF',
  'CLASSIC',
  'SHORTY',
  'FRENZY',
  'OUTLAW',
  'VANDAL',
  'GHOST',
  'BUCKY',
  'JUDGE',
  'ARES',
  'ODIN',
];

String? _extractWeaponType(String displayName) {
  final upper = displayName.toUpperCase();
  for (final weapon in _knownWeapons) {
    if (RegExp('\\b$weapon\\b').hasMatch(upper)) {
      return weapon;
    }
  }
  return null;
}

/// Full-width horizontal tactical weapon banner for Daily Store.
class SkinCard extends StatelessWidget {
  const SkinCard({
    required this.item,
    this.slotNumber,
    super.key,
  });

  final StoreSkinItem item;
  final int? slotNumber;

  @override
  Widget build(BuildContext context) {
    final tier = item.tier;
    final accent = _parseTierColor(tier?.highlightColorHex);
    final slotLabel = slotNumber?.toString().padLeft(2, '0');
    final weaponWatermark =
        tier?.weaponName?.toUpperCase() ?? _extractWeaponType(item.displayName);
    final priceVp = item.priceVp;

    return SizedBox(
      height: 122,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      accent.withValues(alpha: 0.16),
                      ValorantColors.navy,
                    ),
                    ValorantColors.voidBg,
                  ],
                ),
                border: const Border.fromBorderSide(
                  BorderSide(color: ValorantColors.hairline),
                ),
              ),
            ),
            Positioned(
              right: 28,
              top: -28,
              child: Transform.rotate(
                angle: -0.32,
                child: Container(
                  width: 96,
                  height: 184,
                  color: Colors.white.withValues(alpha: 0.03),
                ),
              ),
            ),
            if (weaponWatermark != null)
              Positioned(
                left: 14,
                top: 2,
                child: IgnorePointer(
                  child: Text(
                    weaponWatermark,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.05),
                      fontSize: 52,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      height: 1,
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(width: 3, color: accent),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: CornerTick(size: 10, color: accent),
            ),
            Positioned(
              left: 88,
              right: 16,
              top: 10,
              bottom: 44,
              child: _SkinImage(iconUrl: item.displayIcon),
            ),
            if (slotLabel != null)
              Positioned(
                left: 14,
                top: 10,
                child: Text(
                  slotLabel,
                  style: const TextStyle(
                    color: ValorantColors.muted,
                    fontFamily: 'monospace',
                    fontSize: 10,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 10,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (tier != null) ...[
                          Text(
                            tier.displayName.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: accent,
                              fontFamily: 'monospace',
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        Row(
                          children: [
                            if (tier?.displayIcon != null) ...[
                              _TierIcon(url: tier!.displayIcon!),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                item.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: ValorantColors.bone,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  height: 1.15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (priceVp != null) ...[
                    const SizedBox(width: 10),
                    _VpBadge(amount: priceVp),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tall vertical tarot-style card for Night Market 2-column grid.
class NightMarketCard extends StatelessWidget {
  const NightMarketCard({
    required this.item,
    this.slotNumber,
    this.forceReveal = false,
    super.key,
  });

  final StoreSkinItem item;
  final int? slotNumber;
  final bool forceReveal;

  @override
  Widget build(BuildContext context) {
    final slotLabel = slotNumber != null
        ? 'NM ${slotNumber.toString().padLeft(2, '0')}'
        : 'NM';

    if (!item.isSeen && !forceReveal) {
      return _ClosedNightMarketCard(slotLabel: slotLabel);
    }

    final tier = item.tier;
    final accent = _parseTierColor(tier?.highlightColorHex);
    final discount = item.discountPercent;
    final originalVp = item.priceVp;
    final discountedVp = item.discountedPriceVp ?? originalVp;

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(
                    accent.withValues(alpha: 0.22),
                    ValorantColors.voidBg,
                  ),
                  ValorantColors.voidBg,
                ],
              ),
              border: Border.fromBorderSide(
                BorderSide(color: accent.withValues(alpha: 0.65)),
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Text(
              slotLabel,
              style: const TextStyle(
                color: ValorantColors.muted,
                fontFamily: 'monospace',
                fontSize: 9,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(
              child: _DiamondStar(size: 10, color: accent),
            ),
          ),
          if (tier?.displayIcon != null)
            Positioned(
              right: 12,
              top: 10,
              child: _TierIcon(url: tier!.displayIcon!),
            ),
          if (discount != null)
            Positioned(
              right: 10,
              top: tier?.displayIcon != null ? 28 : 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                color: ValorantColors.red,
                child: Text(
                  '-$discount%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            top: 38,
            bottom: discountedVp != null ? 68 : 52,
            child: _SkinImage(iconUrl: item.displayIcon),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 32,
                  child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      item.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: ValorantColors.bone,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        height: 1.18,
                      ),
                    ),
                  ),
                ),
                if (discountedVp != null) ...[
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (originalVp != null &&
                            item.discountedPriceVp != null &&
                            originalVp != discountedVp) ...[
                          Text(
                            _formatVp(originalVp),
                            style: const TextStyle(
                              color: ValorantColors.muted,
                              fontFamily: 'monospace',
                              fontSize: 10,
                              decoration: TextDecoration.lineThrough,
                              decorationColor: ValorantColors.red,
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        const ValorantPointsIcon(size: 13),
                        const SizedBox(width: 4),
                        Text(
                          _formatVp(discountedVp),
                          style: const TextStyle(
                            color: ValorantColors.bone,
                            fontFamily: 'monospace',
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (tier != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    tier.displayName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent,
                      fontFamily: 'monospace',
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(height: 3, color: accent),
          ),
        ],
      ),
    );
  }
}

class _ClosedNightMarketCard extends StatelessWidget {
  const _ClosedNightMarketCard({required this.slotLabel});

  final String slotLabel;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  ValorantColors.navy,
                  ValorantColors.voidBg,
                ],
              ),
              border: Border.fromBorderSide(
                BorderSide(color: ValorantColors.hairline),
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Text(
              slotLabel,
              style: const TextStyle(
                color: ValorantColors.muted,
                fontFamily: 'monospace',
                fontSize: 9,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(
              child: _DiamondStar(size: 10, color: ValorantColors.muted),
            ),
          ),
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 28,
                    color: ValorantColors.muted,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Belum dibuka di game',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ValorantColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(height: 3, color: ValorantColors.hairline),
          ),
        ],
      ),
    );
  }
}

class _VpBadge extends StatelessWidget {
  const _VpBadge({required this.amount});

  final int amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: ValorantColors.voidBg.withValues(alpha: 0.85),
        border: Border.all(color: ValorantColors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ValorantPointsIcon(size: 15),
          const SizedBox(width: 6),
          Text(
            _formatVp(amount),
            style: const TextStyle(
              color: ValorantColors.bone,
              fontFamily: 'monospace',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _TierIcon extends StatelessWidget {
  const _TierIcon({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      width: 14,
      height: 14,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }
}

class _SkinImage extends StatelessWidget {
  const _SkinImage({required this.iconUrl});

  final String? iconUrl;

  @override
  Widget build(BuildContext context) {
    final url = iconUrl;
    if (url == null) {
      return const _SkinPlaceholderIcon();
    }

    return Image.network(
      url,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const _SkinPlaceholderIcon(),
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }
        return const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
    );
  }
}

class _SkinPlaceholderIcon extends StatelessWidget {
  const _SkinPlaceholderIcon();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        size: 28,
        color: ValorantColors.muted,
      ),
    );
  }
}

class _DiamondStar extends StatelessWidget {
  const _DiamondStar({
    required this.size,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _DiamondStarPainter(color),
    );
  }
}

class _DiamondStarPainter extends CustomPainter {
  const _DiamondStarPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final path = Path()
      ..moveTo(cx, 0)
      ..lineTo(cx * 1.28, cy * 0.72)
      ..lineTo(size.width, cy)
      ..lineTo(cx * 1.28, cy * 1.28)
      ..lineTo(cx, size.height)
      ..lineTo(cx * 0.72, cy * 1.28)
      ..lineTo(0, cy)
      ..lineTo(cx * 0.72, cy * 0.72)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _DiamondStarPainter oldDelegate) =>
      oldDelegate.color != color;
}
