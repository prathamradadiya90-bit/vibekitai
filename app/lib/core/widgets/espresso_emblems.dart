import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Hand-crafted vector flame crest used in Streak chips, cards, and hero displays.
class EspressoFlameBadge extends StatelessWidget {
  final double size;
  final bool active;

  const EspressoFlameBadge({
    super.key,
    this.size = 18,
    this.active = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _EspressoFlamePainter(active: active),
      ),
    );
  }
}

class _EspressoFlamePainter extends CustomPainter {
  final bool active;
  const _EspressoFlamePainter({required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outerPath = Path()
      ..moveTo(w * 0.50, h * 0.06)
      ..cubicTo(w * 0.68, h * 0.24, w * 0.88, h * 0.42, w * 0.84, h * 0.67)
      ..cubicTo(w * 0.81, h * 0.86, w * 0.67, h * 0.95, w * 0.50, h * 0.95)
      ..cubicTo(w * 0.31, h * 0.95, w * 0.17, h * 0.84, w * 0.16, h * 0.64)
      ..cubicTo(w * 0.15, h * 0.45, w * 0.28, h * 0.33, w * 0.34, h * 0.26)
      ..cubicTo(w * 0.33, h * 0.36, w * 0.37, h * 0.41, w * 0.41, h * 0.39)
      ..cubicTo(w * 0.41, h * 0.24, w * 0.45, h * 0.13, w * 0.50, h * 0.06)
      ..close();

    final outerPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: active
            ? const [Color(0xFFFFC15E), AppColors.emberOrange]
            : const [Color(0xFF9E8D7B), Color(0xFF6B5D52)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(outerPath, outerPaint);

    final innerPath = Path()
      ..moveTo(w * 0.50, h * 0.43)
      ..cubicTo(w * 0.61, h * 0.55, w * 0.67, h * 0.67, w * 0.64, h * 0.79)
      ..cubicTo(w * 0.61, h * 0.87, w * 0.56, h * 0.90, w * 0.50, h * 0.90)
      ..cubicTo(w * 0.42, h * 0.90, w * 0.36, h * 0.84, w * 0.36, h * 0.74)
      ..cubicTo(w * 0.36, h * 0.61, w * 0.43, h * 0.51, w * 0.50, h * 0.43)
      ..close();

    final innerPaint = Paint()
      ..color = active ? const Color(0xFFFFF1C1) : const Color(0xFFD5C8BA);
    canvas.drawPath(innerPath, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _EspressoFlamePainter oldDelegate) =>
      oldDelegate.active != active;
}

/// Sculpted 5-point star burst emblem for review prompts and featured ratings.
class EspressoStarCrest extends StatelessWidget {
  final double size;
  final Color color;

  const EspressoStarCrest({
    super.key,
    this.size = 30,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _EspressoStarPainter(color: color),
      ),
    );
  }
}

class _EspressoStarPainter extends CustomPainter {
  final Color color;
  const _EspressoStarPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width * 0.45;
    final innerRadius = size.width * 0.21;
    final path = Path();

    for (int i = 0; i < 10; i++) {
      final radius = i.isEven ? outerRadius : innerRadius;
      final angle = -math.pi / 2 + (i * math.pi / 5);
      final pt = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EspressoStarPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Geometric 6-branch frost crystal used for Streak Freeze protection.
class EspressoFreezeEmblem extends StatelessWidget {
  final double size;
  final Color color;

  const EspressoFreezeEmblem({
    super.key,
    this.size = 24,
    this.color = const Color(0xFF3F6B45),
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _EspressoFreezePainter(color: color),
      ),
    );
  }
}

class _EspressoFreezePainter extends CustomPainter {
  final Color color;
  const _EspressoFreezePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;
    final paint = Paint()
      ..color = color
      ..strokeWidth = math.max(1.5, size.width * 0.085)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < 6; i++) {
      final angle = (i * math.pi) / 3 - math.pi / 6;
      final tip = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      canvas.drawLine(center, tip, paint);

      final branchOrigin = Offset(
        center.dx + (r * 0.58) * math.cos(angle),
        center.dy + (r * 0.58) * math.sin(angle),
      );
      final branchLen = r * 0.28;
      for (final side in [-1.0, 1.0]) {
        final bAngle = angle + side * (math.pi / 4);
        final bTip = Offset(
          branchOrigin.dx + branchLen * math.cos(bAngle),
          branchOrigin.dy + branchLen * math.sin(bAngle),
        );
        canvas.drawLine(branchOrigin, bTip, paint);
      }
    }

    canvas.drawCircle(
      center,
      size.width * 0.11,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _EspressoFreezePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Level-tiered geometric crest: Spark (Lv 1-2), Compass Star (Lv 3-4), Royal Crown (Lv 5+).
class EspressoRankEmblem extends StatelessWidget {
  final int level;
  final double size;

  const EspressoRankEmblem({
    super.key,
    required this.level,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _EspressoRankPainter(level: level),
      ),
    );
  }
}

class _EspressoRankPainter extends CustomPainter {
  final int level;
  const _EspressoRankPainter({required this.level});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (level >= 5) {
      final crown = Path()
        ..moveTo(w * 0.14, h * 0.74)
        ..lineTo(w * 0.10, h * 0.30)
        ..lineTo(w * 0.34, h * 0.50)
        ..lineTo(w * 0.50, h * 0.20)
        ..lineTo(w * 0.66, h * 0.50)
        ..lineTo(w * 0.90, h * 0.30)
        ..lineTo(w * 0.86, h * 0.74)
        ..close();

      canvas.drawPath(
        crown,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE082), AppColors.amberGold],
          ).createShader(Rect.fromLTWH(0, 0, w, h)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.16, h * 0.79, w * 0.68, h * 0.09),
          Radius.circular(h * 0.05),
        ),
        Paint()..color = AppColors.amberGold,
      );
      return;
    }

    if (level >= 3) {
      final center = Offset(w / 2, h / 2);
      final path = Path();
      for (int i = 0; i < 8; i++) {
        final radius = i.isEven ? w * 0.44 : w * 0.19;
        final angle = -math.pi / 2 + (i * math.pi / 4);
        final p = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()..color = AppColors.amberGold,
      );
      return;
    }

    // Crisp geometric bolt
    final bolt = Path()
      ..moveTo(w * 0.56, h * 0.08)
      ..lineTo(w * 0.22, h * 0.54)
      ..lineTo(w * 0.47, h * 0.54)
      ..lineTo(w * 0.40, h * 0.92)
      ..lineTo(w * 0.78, h * 0.44)
      ..lineTo(w * 0.53, h * 0.44)
      ..close();

    canvas.drawPath(
      bolt,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.accentWarm, AppColors.emberOrange],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  @override
  bool shouldRepaint(covariant _EspressoRankPainter oldDelegate) =>
      oldDelegate.level != level;
}

/// Precision radar target emblem for Vibe Check and scanner banners.
class EspressoTargetEmblem extends StatelessWidget {
  final double size;
  final Color color;

  const EspressoTargetEmblem({
    super.key,
    this.size = 24,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _EspressoTargetPainter(color: color),
      ),
    );
  }
}

class _EspressoTargetPainter extends CustomPainter {
  final Color color;
  const _EspressoTargetPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, size.width * 0.08);

    canvas.drawCircle(center, size.width * 0.41, ringPaint);
    canvas.drawCircle(
      center,
      size.width * 0.24,
      Paint()
        ..color = color.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.3, size.width * 0.07),
    );
    canvas.drawCircle(
      center,
      size.width * 0.10,
      Paint()..color = AppColors.emberOrange,
    );
  }

  @override
  bool shouldRepaint(covariant _EspressoTargetPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Hexagonal shield badge for achievements, streak milestones, and unlock toasts.
class EspressoAchievementEmblem extends StatelessWidget {
  final String badgeKey;
  final bool unlocked;
  final double size;

  const EspressoAchievementEmblem({
    super.key,
    required this.badgeKey,
    this.unlocked = true,
    this.size = 50,
  });

  static _BadgeMeta _resolve(String key) {
    switch (key.trim()) {
      case 'first_spark':
      case 'spark':
      case '\u26A1':
        return const _BadgeMeta(
          icon: Icons.bolt_rounded,
          tint: AppColors.amberGold,
        );
      case 'tone_master':
      case 'persona':
      case '\u{1F3AD}':
        return const _BadgeMeta(
          icon: Icons.auto_awesome_rounded,
          tint: AppColors.accent,
        );
      case 'polyglot':
      case '\u{1F310}':
        return const _BadgeMeta(
          icon: Icons.translate_rounded,
          tint: AppColors.sageGreen,
        );
      case 'card_artisan':
      case 'canvas':
      case '\u{1F3A8}':
        return const _BadgeMeta(
          icon: Icons.palette_outlined,
          tint: AppColors.accentPink,
        );
      case 'challenge_solver':
      case 'radar':
      case '\u{1F3AF}':
        return const _BadgeMeta(
          icon: Icons.radar_rounded,
          tint: AppColors.emberOrange,
        );
      case 'streak_warrior':
      case 'bronze_streak':
      case 'day_3':
      case '\u{1F949}':
        return const _BadgeMeta(
          icon: Icons.local_fire_department_rounded,
          tint: Color(0xFFCD7F32),
        );
      case 'streak_champion':
      case 'silver_streak':
      case 'day_7':
      case '\u{1F948}':
        return const _BadgeMeta(
          icon: Icons.whatshot_rounded,
          tint: Color(0xFF94A3B8),
        );
      case 'day_14':
      case 'gold_streak':
      case '\u{1F947}':
        return const _BadgeMeta(
          icon: Icons.military_tech_rounded,
          tint: AppColors.amberGold,
        );
      case 'vip_creator':
      case 'vip_crown':
      case 'day_30':
      case '\u{1F451}':
        return const _BadgeMeta(
          icon: Icons.workspace_premium_rounded,
          tint: AppColors.amberGold,
        );
      default:
        return const _BadgeMeta(
          icon: Icons.star_rounded,
          tint: AppColors.primary,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final meta = _resolve(badgeKey);
    final activeColor = unlocked
        ? meta.tint
        : (isDark ? Colors.white30 : Colors.black26);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _HexShieldPainter(
              color: activeColor,
              unlocked: unlocked,
              isDark: isDark,
            ),
          ),
          Icon(
            meta.icon,
            size: size * 0.44,
            color: unlocked
                ? activeColor
                : (isDark ? Colors.white38 : Colors.black38),
          ),
        ],
      ),
    );
  }
}

class _BadgeMeta {
  final IconData icon;
  final Color tint;
  const _BadgeMeta({required this.icon, required this.tint});
}

class _HexShieldPainter extends CustomPainter {
  final Color color;
  final bool unlocked;
  final bool isDark;

  const _HexShieldPainter({
    required this.color,
    required this.unlocked,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width * 0.45;
    final path = Path();
    for (int i = 0; i < 6; i++) {
      final angle = -math.pi / 2 + (i * math.pi / 3);
      final pt = Offset(cx + r * math.cos(angle), cy + r * math.sin(angle));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    final fillPaint = Paint()
      ..color = unlocked
          ? color.withValues(alpha: isDark ? 0.22 : 0.14)
          : (isDark
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.black.withValues(alpha: 0.04));

    final strokePaint = Paint()
      ..color = unlocked
          ? color.withValues(alpha: 0.85)
          : (isDark ? Colors.white24 : Colors.black26)
      ..style = PaintingStyle.stroke
      ..strokeWidth = unlocked ? 1.8 : 1.2;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _HexShieldPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.unlocked != unlocked ||
      oldDelegate.isDark != isDark;
}

/// Faceted centerpiece crest for Aura Radar archetypes.
class EspressoAuraEmblem extends StatelessWidget {
  final String archetypeKey;
  final double size;

  const EspressoAuraEmblem({
    super.key,
    required this.archetypeKey,
    this.size = 78,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final IconData icon;
    final Color tint;

    switch (archetypeKey) {
      case 'rizz':
        icon = Icons.auto_awesome_rounded;
        tint = AppColors.amberGold;
        break;
      case 'unbothered':
        icon = Icons.diamond_outlined;
        tint = AppColors.sageGreen;
        break;
      case 'golden':
        icon = Icons.wb_sunny_rounded;
        tint = AppColors.accent;
        break;
      case 'mystic':
        icon = Icons.nightlight_round;
        tint = AppColors.accentWarm;
        break;
      case 'savage':
      default:
        icon = Icons.bolt_rounded;
        tint = AppColors.emberOrange;
        break;
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _AuraOrbitPainter(tint: tint, isDark: isDark),
          ),
          Container(
            width: size * 0.60,
            height: size * 0.60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tint.withValues(alpha: isDark ? 0.24 : 0.16),
              border: Border.all(
                color: tint.withValues(alpha: 0.75),
                width: 1.6,
              ),
            ),
            child: Icon(
              icon,
              size: size * 0.32,
              color: tint,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuraOrbitPainter extends CustomPainter {
  final Color tint;
  final bool isDark;
  const _AuraOrbitPainter({required this.tint, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      size.width * 0.45,
      Paint()
        ..color = tint.withValues(alpha: isDark ? 0.28 : 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // 4 cardinal accent dots on orbital ring
    final r = size.width * 0.45;
    final dotPaint = Paint()..color = tint;
    for (int i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      canvas.drawCircle(
        Offset(center.dx + r * math.cos(a), center.dy + r * math.sin(a)),
        2.5,
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AuraOrbitPainter oldDelegate) =>
      oldDelegate.tint != tint || oldDelegate.isDark != isDark;
}

/// Compact structured icon + text pill for card tags, mode strips, and onboarding tags.
class StudioPillBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final Color? backgroundColor;
  final Color? borderColor;

  const StudioPillBadge({
    super.key,
    required this.icon,
    required this.label,
    this.color,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = color ?? (isDark ? AppColors.accentWarm : AppColors.primary);
    final bg = backgroundColor ??
        (isDark ? AppColors.surfaceElevatedDark : AppColors.surfaceCardLight);
    final border = borderColor ?? (isDark ? AppColors.borderDark : AppColors.borderLight);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: fg,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
