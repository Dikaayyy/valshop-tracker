import 'dart:math' as math;

import 'package:flutter/material.dart';

abstract final class ValorantColors {
  static const Color voidBg = Color(0xFF0B1219);
  static const Color navy = Color(0xFF0F1923);
  static const Color surface = Color(0xFF16232F);
  static const Color red = Color(0xFFFF4655);
  static const Color redSurface = Color(0xFF231219);
  static const Color bone = Color(0xFFECE8E1);
  static const Color muted = Color(0xFF8B9EB0);
  static const Color hairline = Color(0x24FFFFFF);
  static const Color hairlineStrong = Color(0x66FFFFFF);
  static const Color redHairline = Color(0x73FF4655);
  static const Color tealOk = Color(0xFF009587);
}

abstract final class ValorantTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: ValorantColors.red,
      onPrimary: Colors.white,
      secondary: ValorantColors.bone,
      onSecondary: ValorantColors.navy,
      error: ValorantColors.red,
      onError: Colors.white,
      surface: ValorantColors.navy,
      onSurface: ValorantColors.bone,
      onSurfaceVariant: ValorantColors.muted,
      surfaceContainerHighest: ValorantColors.surface,
      errorContainer: ValorantColors.redSurface,
      onErrorContainer: ValorantColors.bone,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ValorantColors.navy,
      appBarTheme: const AppBarTheme(
        backgroundColor: ValorantColors.voidBg,
        foregroundColor: ValorantColors.bone,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ValorantColors.red,
        linearTrackColor: ValorantColors.hairline,
      ),
      dividerColor: ValorantColors.hairline,
    );
  }
}

/// Iconic sharp 0px double-bordered Valorant primary CTA.
class ValorantButton extends StatelessWidget {
  const ValorantButton({
    required this.label,
    required this.onPressed,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;

    final inner = Material(
      color: enabled
          ? ValorantColors.red
          : ValorantColors.red.withValues(alpha: 0.4),
      shape: const RoundedRectangleBorder(),
      child: InkWell(
        onTap: onPressed,
        splashColor: Colors.white.withValues(alpha: 0.16),
        highlightColor: Colors.black.withValues(alpha: 0.12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          alignment: Alignment.center,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.0,
              height: 1.1,
            ),
          ),
        ),
      ),
    );

    return Container(
      width: expand ? double.infinity : null,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        border: Border.all(
          color: enabled
              ? ValorantColors.hairlineStrong
              : ValorantColors.hairline,
        ),
      ),
      child: inner,
    );
  }
}

/// Sharp bordered icon action button for the tactical top bar.
class ValorantIconButton extends StatelessWidget {
  const ValorantIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.highlight = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: highlight ? ValorantColors.red : ValorantColors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: highlight
                ? ValorantColors.red
                : ValorantColors.hairline,
          ),
        ),
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 18,
              color: enabled
                  ? ValorantColors.bone
                  : ValorantColors.muted.withValues(alpha: 0.45),
            ),
          ),
        ),
      ),
    );
  }
}

/// Minimal geometric Valorant-inspired V mark.
class ValorantLogoMark extends StatelessWidget {
  const ValorantLogoMark({
    this.size = 22,
    this.color = ValorantColors.red,
    super.key,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size * 1.22, size),
      painter: _VMarkPainter(color),
    );
  }
}

/// Official Valorant Points (VP) emblem: circular ring + V mark.
class ValorantPointsIcon extends StatelessWidget {
  const ValorantPointsIcon({
    this.size = 16,
    this.color = ValorantColors.bone,
    super.key,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color,
          width: (size * 0.09).clamp(1.1, 1.8),
        ),
      ),
      alignment: Alignment.center,
      child: ValorantLogoMark(
        size: size * 0.50,
        color: color,
      ),
    );
  }
}

class _VMarkPainter extends CustomPainter {
  const _VMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Exact silhouette from the 24x24 Valorant V mark (y spans 2.15..21.85).
    final sx = size.width / 24.0;
    final sy = size.height / 19.70;
    const yOffset = 2.15;
    double px(double x) => x * sx;
    double py(double y) => (y - yOffset) * sy;

    final paint = Paint()..color = color;

    // Left full blade: outer vertical edge dropping to slanted foot.
    final left = Path()
      ..moveTo(px(0.0), py(2.17))
      ..lineTo(px(0.0), py(11.79))
      ..lineTo(px(7.92), py(21.65))
      ..lineTo(px(15.80), py(21.65))
      ..close();

    // Right cropped blade: outer vertical edge meeting floating slash.
    final right = Path()
      ..moveTo(px(24.0), py(2.15))
      ..lineTo(px(13.54), py(15.19))
      ..lineTo(px(21.41), py(15.19))
      ..lineTo(px(24.0), py(11.96))
      ..close();

    canvas.drawPath(left, paint);
    canvas.drawPath(right, paint);
  }

  @override
  bool shouldRepaint(covariant _VMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Faint diagonal glass shards + hairline tactical grid for auth screens.
class TacticalBackdropPainter extends CustomPainter {
  const TacticalBackdropPainter({this.accentOpacity = 0.24});

  final double accentOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;

    final step = math.max(56.0, size.width / 6);
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final shardLeft = Path()
      ..moveTo(0, size.height * 0.42)
      ..lineTo(size.width * 0.48, size.height * 0.22)
      ..lineTo(size.width * 0.14, size.height * 0.56)
      ..lineTo(0, size.height * 0.62)
      ..close();

    final shardRight = Path()
      ..moveTo(size.width, size.height * 0.12)
      ..lineTo(size.width * 0.46, size.height * 0.34)
      ..lineTo(size.width * 0.72, size.height * 0.12)
      ..close();

    final redShader = LinearGradient(
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
      colors: [
        ValorantColors.red.withValues(alpha: accentOpacity),
        ValorantColors.red.withValues(alpha: 0.02),
      ],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.65));

    final shardPaint = Paint()..shader = redShader;
    canvas.drawPath(shardLeft, shardPaint);
    canvas.drawPath(shardRight, shardPaint);

    final edgePaint = Paint()
      ..color = ValorantColors.red.withValues(alpha: accentOpacity * 1.6)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(0, size.height * 0.46),
      Offset(size.width * 0.5, size.height * 0.24),
      edgePaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.48, size.height * 0.33),
      Offset(size.width, size.height * 0.14),
      edgePaint,
    );
  }

  @override
  bool shouldRepaint(covariant TacticalBackdropPainter oldDelegate) =>
      oldDelegate.accentOpacity != accentOpacity;
}

/// Top-right L-bracket corner tick used across tactical cards.
class CornerTick extends StatelessWidget {
  const CornerTick({
    this.size = 10,
    this.color = ValorantColors.red,
    super.key,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _CornerTickPainter(color),
    );
  }
}

class _CornerTickPainter extends CustomPainter {
  const _CornerTickPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerTickPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Thin section rule with solid red accent segment on the left.
class TacticalRule extends StatelessWidget {
  const TacticalRule({
    this.accentWidth = 48,
    super.key,
  });

  final double accentWidth;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: accentWidth,
          height: 2,
          color: ValorantColors.red,
        ),
        Expanded(
          child: Container(
            height: 1,
            color: ValorantColors.hairline,
          ),
        ),
      ],
    );
  }
}
