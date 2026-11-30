import 'dart:ui';
import 'package:flutter/material.dart';

/// Clean, authentic light-frosted glassmorphism inspired by native mobile & desktop
/// utility apps (crisp ink contrast, neutral slate canvas, soft frosted translucency).
class SafarColors {
  static const canvasTop = Color(0xFFF3F6FB);
  static const canvasBottom = Color(0xFFE7EDF6);
  static const darkCanvasTop = Color(0xFF090E1A);
  static const darkCanvasBottom = Color(0xFF111827);
  static const primary = Color(0xFF1D4ED8); // clean cobalt blue
  static const primaryDark = Color(0xFF60A5FA);
  static const accent = Color(0xFF0F766E); // calm teal
  static const warn = Color(0xFFD97706);
  static const danger = Color(0xFFDC2626);
  static const ok = Color(0xFF059669);
  static const ink = Color(0xFF0F172A);
  static const inkMuted = Color(0xFF475569);
  static const border = Color(0xFFD7E0EC);
  static const darkInk = Color(0xFFF1F5F9);
  static const darkInkMuted = Color(0xFF94A3B8);
  static const darkBorder = Color(0xFF283548);
}

ThemeData buildSafarTheme({bool dark = false}) {
  final ink = dark ? SafarColors.darkInk : SafarColors.ink;
  final border = dark ? SafarColors.darkBorder : SafarColors.border;
  final primary = dark ? SafarColors.primaryDark : SafarColors.primary;
  final base = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: SafarColors.primary,
      brightness: dark ? Brightness.dark : Brightness.light,
      surface: dark ? const Color(0xFF161F30) : Colors.white,
    ),
    scaffoldBackgroundColor: Colors.transparent,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: ink,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1E293B).withValues(alpha: 0.72) : Colors.white.withValues(alpha: 0.72),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? const Color(0xFF172033).withValues(alpha: 0.96) : Colors.white.withValues(alpha: 0.96),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? const Color(0xFF111827) : const Color(0xFFF8FAFC),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    ),
  );
}

class GlassBackdrop extends StatelessWidget {
  final Widget child;
  const GlassBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [SafarColors.darkCanvasTop, Color(0xFF0E1628), SafarColors.darkCanvasBottom]
              : const [SafarColors.canvasTop, Color(0xFFEEF3FA), SafarColors.canvasBottom],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -110,
            right: -70,
            child: IgnorePointer(
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      SafarColors.primary.withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -120,
            left: -80,
            child: IgnorePointer(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      SafarColors.accent.withValues(alpha: 0.07),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? tint;
  final VoidCallback? onTap;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.radius = 16,
    this.tint,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderRadius = BorderRadius.circular(radius);
    final fillTop = tint != null
        ? tint!.withValues(alpha: isDark ? 0.18 : 0.10)
        : (isDark ? const Color(0xFF1E293B).withValues(alpha: 0.72) : Colors.white.withValues(alpha: 0.80));
    final fillBot = tint != null
        ? tint!.withValues(alpha: isDark ? 0.08 : 0.04)
        : (isDark ? const Color(0xFF0F172A).withValues(alpha: 0.56) : Colors.white.withValues(alpha: 0.62));
    final borderColor = tint != null
        ? tint!.withValues(alpha: isDark ? 0.36 : 0.28)
        : (isDark ? Colors.white.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.9));

    final box = ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [fillTop, fillBot],
            ),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
    final wrapped = onTap == null
        ? box
        : Material(
            color: Colors.transparent,
            child: InkWell(borderRadius: borderRadius, onTap: onTap, child: box),
          );
    return margin == null ? wrapped : Padding(padding: margin!, child: wrapped);
  }
}

class GlassPill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color color;

  const GlassPill(this.text, {super.key, this.icon, this.color = SafarColors.primary});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effective = isDark && color == SafarColors.inkMuted
        ? SafarColors.darkInkMuted
        : (isDark && color == SafarColors.primary ? SafarColors.primaryDark : color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: effective.withValues(alpha: isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: effective.withValues(alpha: isDark ? 0.35 : 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: effective),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: effective),
            ),
          ),
        ],
      ),
    );
  }
}

class SafarLogoMark extends StatelessWidget {
  final double size;
  const SafarLogoMark({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D4ED8), Color(0xFF0F766E)],
        ),
        boxShadow: [
          BoxShadow(
            color: SafarColors.primary.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.shield_outlined, size: size * 0.62, color: Colors.white.withValues(alpha: 0.92)),
          Icon(Icons.directions_car_filled, size: size * 0.30, color: Colors.white),
        ],
      ),
    );
  }
}
