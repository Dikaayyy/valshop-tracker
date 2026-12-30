import 'dart:math' as math;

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
class NightMarketCard extends StatefulWidget {
  const NightMarketCard({
    required this.item,
    this.slotNumber,
    this.forceReveal = false,
    this.onTapClosed,
    super.key,
  });

  final StoreSkinItem item;
  final int? slotNumber;
  final bool forceReveal;
  final VoidCallback? onTapClosed;

  @override
  State<NightMarketCard> createState() => _NightMarketCardState();
}

class _NightMarketCardState extends State<NightMarketCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  late final Animation<double> _flipCurve;
  bool _hasRevealed = false;

  bool get _shouldReveal => widget.item.isSeen || widget.forceReveal;

  @override
  void initState() {
    super.initState();
    _hasRevealed = _shouldReveal;
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
      value: _shouldReveal ? 1.0 : 0.0,
    );
    _flipCurve = CurvedAnimation(
      parent: _flipController,
      curve: const Cubic(0.22, 0.61, 0.36, 1.0),
    );
  }

  @override
  void didUpdateWidget(covariant NightMarketCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasRevealed = oldWidget.item.isSeen || oldWidget.forceReveal;
    if (widget.item.uuid != oldWidget.item.uuid) {
      _hasRevealed = _shouldReveal;
      _flipController.value = _shouldReveal ? 1.0 : 0.0;
    } else if (!wasRevealed && _shouldReveal && !_hasRevealed) {
      _hasRevealed = true;
      _flipController.forward(from: 0.0);
    } else if (wasRevealed && !_shouldReveal) {
      _hasRevealed = false;
      _flipController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slotLabel = widget.slotNumber != null
        ? 'NM ${widget.slotNumber.toString().padLeft(2, '0')}'
        : 'NM';
    final accent = _parseTierColor(widget.item.tier?.highlightColorHex);

    return AnimatedBuilder(
      animation: _flipController,
      builder: (context, _) {
        final raw = _flipController.value;
        if (raw <= 0.0) {
          return _ClosedNightMarketCard(
            tier: widget.item.tier,
            onTap: widget.onTapClosed,
          );
        }
        if (raw >= 1.0) {
          return _RevealedNightMarketCard(
            item: widget.item,
            slotLabel: slotLabel,
          );
        }

        // Smooth physical spin curve + subtle lift & tilt.
        final t = _flipCurve.value;
        final isBackVisible = t < 0.5;
        final angle = t * math.pi;
        final airAmount = math.sin(raw * math.pi);
        final scale = 1.0 + (airAmount * 0.08);
        final tiltX = airAmount * -0.08;

        // Slight settle overshoot near end of reveal.
        final settle = raw > 0.72
            ? math.sin(((raw - 0.72) / 0.28) * math.pi) * 0.025
            : 0.0;

        // Specular gleam sweeps across right after swap (t >= 0.45).
        final gleamProgress = ((raw - 0.42) / 0.50).clamp(0.0, 1.0);
        final gleamActive = raw >= 0.42 && raw < 0.94;
        final flashOpacity = raw >= 0.46
            ? (1.0 - ((raw - 0.46) / 0.54)).clamp(0.0, 1.0) * 0.34
            : 0.0;

        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0016)
          ..rotateX(tiltX)
          ..rotateY(isBackVisible ? angle : angle - math.pi)
          ..multiply(Matrix4.diagonal3Values(scale + settle, scale + settle, 1));

        final face = isBackVisible
            ? _ClosedNightMarketCard(
                tier: widget.item.tier,
                onTap: widget.onTapClosed,
              )
            : _RevealedNightMarketCard(
                item: widget.item,
                slotLabel: slotLabel,
              );

        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: airAmount * 0.42),
                  blurRadius: 18 * airAmount,
                  spreadRadius: 1.5 * airAmount,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: airAmount * 0.55),
                  blurRadius: 16 * airAmount,
                  offset: Offset(0, 8 * airAmount),
                ),
              ],
            ),
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  face,
                  if (flashOpacity > 0.0)
                    IgnorePointer(
                      child: ColoredBox(
                        color: accent.withValues(alpha: flashOpacity),
                      ),
                    ),
                  if (gleamActive)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(-1.8 + gleamProgress * 3.6, -0.8),
                            end: Alignment(-0.8 + gleamProgress * 3.6, 0.8),
                            colors: [
                              Colors.transparent,
                              Colors.white.withValues(alpha: 0.28),
                              accent.withValues(alpha: 0.22),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.45, 0.65, 1.0],
                          ),
                        ),
                      ),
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

class _RevealedNightMarketCard extends StatelessWidget {
  const _RevealedNightMarketCard({
    required this.item,
    required this.slotLabel,
  });

  final StoreSkinItem item;
  final String slotLabel;

  @override
  Widget build(BuildContext context) {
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
  const _ClosedNightMarketCard({
    this.tier,
    this.onTap,
  });

  final SkinTierInfo? tier;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = _parseTierColor(tier?.highlightColorHex);
    final tierName = (tier?.displayName ?? '').toLowerCase();

    return Semantics(
      label: 'Belum dibuka di game',
      button: true,
      container: true,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _SealedNightMarketPainter(
                accent: accent,
                tierName: tierName,
              ),
              child: const SizedBox.expand(),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                splashColor: accent.withValues(alpha: 0.25),
                highlightColor: accent.withValues(alpha: 0.12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SealedNightMarketPainter extends CustomPainter {
  const _SealedNightMarketPainter({
    required this.accent,
    required this.tierName,
  });

  final Color accent;
  final String tierName;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    // 1. Subtle rarity-tinted dark gradient background.
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.alphaBlend(
            accent.withValues(alpha: 0.16),
            ValorantColors.navy,
          ),
          Color.alphaBlend(
            accent.withValues(alpha: 0.06),
            ValorantColors.voidBg,
          ),
          const Color(0xFF0A0F16),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // 2. Subtle diagonal argyle cross-hatch lattice.
    final latticePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.045)
      ..strokeWidth = 1;
    const step = 36.0;
    for (var d = -h; d < w + h; d += step) {
      canvas.drawLine(Offset(d, 0), Offset(d + h, h), latticePaint);
      canvas.drawLine(Offset(d + h, 0), Offset(d, h), latticePaint);
    }

    // 3. Four symmetric side triangles (top & bottom fins).
    final topTriPaint = Paint()..color = accent.withValues(alpha: 0.10);
    final botTriPaint = Paint()..color = accent.withValues(alpha: 0.13);
    final triW = w * 0.115;
    final triH = h * 0.12;
    final sidePad = w * 0.065;
    final topY = h * 0.12;
    final botY = h * 0.70;

    final triTL = Path()
      ..moveTo(sidePad, topY)
      ..lineTo(sidePad + triW, topY + triH / 2)
      ..lineTo(sidePad, topY + triH)
      ..close();
    final triTR = Path()
      ..moveTo(w - sidePad, topY)
      ..lineTo(w - sidePad - triW, topY + triH / 2)
      ..lineTo(w - sidePad, topY + triH)
      ..close();
    final triBL = Path()
      ..moveTo(sidePad, botY + triH)
      ..lineTo(sidePad + triW, botY)
      ..lineTo(sidePad + triW, botY + triH)
      ..close();
    final triBR = Path()
      ..moveTo(w - sidePad, botY)
      ..lineTo(w - sidePad - triW, botY + triH)
      ..lineTo(w - sidePad, botY + triH)
      ..close();

    canvas.drawPath(triTL, topTriPaint);
    canvas.drawPath(triTR, topTriPaint);
    canvas.drawPath(triBL, botTriPaint);
    canvas.drawPath(triBR, botTriPaint);

    // 4. Stepped envelope / circuit Y-fold lines leading toward the center diamond.
    final foldPaint = Paint()
      ..color = accent.withValues(alpha: 0.42)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    final foldStartY = h * 0.27;
    final foldL = Path()
      ..moveTo(0, foldStartY)
      ..lineTo(w * 0.052, foldStartY + h * 0.05)
      ..lineTo(w * 0.052, foldStartY + h * 0.095)
      ..lineTo(w * 0.115, foldStartY + h * 0.14)
      ..lineTo(w * 0.30, foldStartY + h * 0.14)
      ..lineTo(w * 0.35, foldStartY + h * 0.175);
    final foldR = Path()
      ..moveTo(w, foldStartY)
      ..lineTo(w * 0.948, foldStartY + h * 0.05)
      ..lineTo(w * 0.948, foldStartY + h * 0.095)
      ..lineTo(w * 0.885, foldStartY + h * 0.14)
      ..lineTo(w * 0.70, foldStartY + h * 0.14)
      ..lineTo(w * 0.65, foldStartY + h * 0.175);
    canvas.drawPath(foldL, foldPaint);
    canvas.drawPath(foldR, foldPaint);

    // 5. Central double-rimmed diamond crest + vertical hanging drop line.
    final cx = w / 2;
    final cy = h * 0.55;
    final outerR = math.min(w, h) * 0.17;
    final innerR = outerR * 0.78;

    final dropEndY = h * 0.89;
    canvas.drawLine(
      Offset(cx, cy + outerR),
      Offset(cx, dropEndY),
      foldPaint,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(cx, h * 0.925),
        width: 2,
        height: 8,
      ),
      Paint()..color = accent,
    );

    final outerDiamond = Path()
      ..moveTo(cx, cy - outerR)
      ..lineTo(cx + outerR, cy)
      ..lineTo(cx, cy + outerR)
      ..lineTo(cx - outerR, cy)
      ..close();
    canvas.drawPath(
      outerDiamond,
      Paint()
        ..color = Color.alphaBlend(
          accent.withValues(alpha: 0.08),
          const Color(0xE60B1219),
        ),
    );
    canvas.drawPath(
      outerDiamond,
      Paint()
        ..color = accent
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );

    final innerDiamond = Path()
      ..moveTo(cx, cy - innerR)
      ..lineTo(cx + innerR, cy)
      ..lineTo(cx, cy + innerR)
      ..lineTo(cx - innerR, cy)
      ..close();
    canvas.drawPath(
      innerDiamond,
      Paint()
        ..color = accent.withValues(alpha: 0.25)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );

    // 6. Rarity silhouette pip inside the diamond.
    _drawTierPip(canvas, Offset(cx, cy), outerR * 0.24, accent, tierName);

    // 7. Outer rarity border + 4 crisp corner studs.
    canvas.drawRect(
      rect.deflate(0.75),
      Paint()
        ..color = accent.withValues(alpha: 0.82)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );

    final studPaint = Paint()..color = accent;
    const s = 4.0;
    canvas.drawRect(const Rect.fromLTWH(0, 0, s, s), studPaint);
    canvas.drawRect(Rect.fromLTWH(w - s, 0, s, s), studPaint);
    canvas.drawRect(Rect.fromLTWH(0, h - s, s, s), studPaint);
    canvas.drawRect(Rect.fromLTWH(w - s, h - s, s, s), studPaint);
  }

  void _drawTierPip(
    Canvas canvas,
    Offset center,
    double r,
    Color color,
    String lowerTierName,
  ) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    if (lowerTierName.contains('select')) {
      canvas.drawCircle(center, r, paint);
      return;
    }

    if (lowerTierName.contains('premium')) {
      final path = Path()
        ..moveTo(center.dx - r, center.dy - r * 0.78)
        ..lineTo(center.dx + r, center.dy - r * 0.78)
        ..lineTo(center.dx, center.dy + r)
        ..close();
      canvas.drawPath(path, paint);
      return;
    }

    if (lowerTierName.contains('exclusive')) {
      final path = Path();
      for (var i = 0; i < 5; i++) {
        final angle = -math.pi / 2 + (i * 2 * math.pi / 5);
        final pt = Offset(
          center.dx + math.cos(angle) * r,
          center.dy + math.sin(angle) * r,
        );
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
      return;
    }

    if (lowerTierName.contains('ultra')) {
      final outer = Path()
        ..moveTo(center.dx, center.dy - r)
        ..lineTo(center.dx + r, center.dy)
        ..lineTo(center.dx, center.dy + r)
        ..lineTo(center.dx - r, center.dy)
        ..close();
      final ir = r * 0.5;
      final inner = Path()
        ..moveTo(center.dx, center.dy - ir)
        ..lineTo(center.dx + ir, center.dy)
        ..lineTo(center.dx, center.dy + ir)
        ..lineTo(center.dx - ir, center.dy)
        ..close();
      canvas.drawPath(outer, paint..strokeWidth = 1.2);
      canvas.drawPath(inner, paint..strokeWidth = 1.2);
      return;
    }

    // Deluxe / fallback: hollow diamond.
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r, center.dy)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SealedNightMarketPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.tierName != tierName;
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
