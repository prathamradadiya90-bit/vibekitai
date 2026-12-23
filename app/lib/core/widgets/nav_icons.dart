import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Custom crisp Lucide-style geometric stroke icons for navigation items.
enum NavIconKind {
  compose,
  stats,
  cards,
  library,
  spark,
  radar,
  award,
  insights,
  pro,
  settings,
}

class NavVectorIcon extends StatelessWidget {
  const NavVectorIcon({
    super.key,
    required this.kind,
    required this.color,
    this.size = 19,
    this.active = false,
  });

  final NavIconKind kind;
  final Color color;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _NavIconPainter(
          kind: kind,
          color: color,
          active: active,
        ),
      ),
    );
  }
}

class _NavIconPainter extends CustomPainter {
  _NavIconPainter({
    required this.kind,
    required this.color,
    required this.active,
  });

  final NavIconKind kind;
  final Color color;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final strokeWidth = (active ? 2.1 : 1.7) * s;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = active ? color.withValues(alpha: 0.16) : Colors.transparent
      ..style = PaintingStyle.fill;

    switch (kind) {
      case NavIconKind.compose:
        // Crisp 4-point editorial spark + subtle dot
        final p = Path()
          ..moveTo(12 * s, 3 * s)
          ..quadraticBezierTo(12.6 * s, 10.6 * s, 20.5 * s, 11.5 * s)
          ..quadraticBezierTo(12.6 * s, 12.4 * s, 12 * s, 20.5 * s)
          ..quadraticBezierTo(11.4 * s, 12.4 * s, 3.5 * s, 11.5 * s)
          ..quadraticBezierTo(11.4 * s, 10.6 * s, 12 * s, 3 * s)
          ..close();
        if (active) canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        canvas.drawCircle(
          Offset(19 * s, 5 * s),
          1.3 * s,
          Paint()..color = color,
        );
        break;

      case NavIconKind.stats:
        // Three rounded vertical pill bars
        final b1 = RRect.fromRectAndRadius(
          Rect.fromLTWH(4 * s, 12 * s, 4 * s, 8 * s),
          Radius.circular(2 * s),
        );
        final b2 = RRect.fromRectAndRadius(
          Rect.fromLTWH(10 * s, 5 * s, 4 * s, 15 * s),
          Radius.circular(2 * s),
        );
        final b3 = RRect.fromRectAndRadius(
          Rect.fromLTWH(16 * s, 9 * s, 4 * s, 11 * s),
          Radius.circular(2 * s),
        );
        if (active) {
          canvas.drawRRect(b1, fill);
          canvas.drawRRect(b2, fill);
          canvas.drawRRect(b3, fill);
        }
        canvas.drawRRect(b1, stroke);
        canvas.drawRRect(b2, stroke);
        canvas.drawRRect(b3, stroke);
        break;

      case NavIconKind.cards:
        // Layered rounded cards
        final back = Path()
          ..moveTo(8 * s, 5 * s)
          ..lineTo(17.5 * s, 5 * s)
          ..quadraticBezierTo(20 * s, 5 * s, 20 * s, 7.5 * s)
          ..lineTo(20 * s, 15 * s);
        canvas.drawPath(back, stroke);
        final front = RRect.fromRectAndRadius(
          Rect.fromLTWH(4 * s, 8.5 * s, 13 * s, 11.5 * s),
          Radius.circular(3.2 * s),
        );
        if (active) canvas.drawRRect(front, fill);
        canvas.drawRRect(front, stroke);
        canvas.drawLine(
          Offset(7.5 * s, 13 * s),
          Offset(13.5 * s, 13 * s),
          stroke,
        );
        canvas.drawLine(
          Offset(7.5 * s, 16.3 * s),
          Offset(11.2 * s, 16.3 * s),
          stroke,
        );
        break;

      case NavIconKind.library:
        // Crisp ribbon bookmark
        final p = Path()
          ..moveTo(6.5 * s, 5.5 * s)
          ..quadraticBezierTo(6.5 * s, 3.5 * s, 8.5 * s, 3.5 * s)
          ..lineTo(15.5 * s, 3.5 * s)
          ..quadraticBezierTo(17.5 * s, 3.5 * s, 17.5 * s, 5.5 * s)
          ..lineTo(17.5 * s, 20 * s)
          ..lineTo(12 * s, 15.8 * s)
          ..lineTo(6.5 * s, 20 * s)
          ..close();
        if (active) canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        break;

      case NavIconKind.spark:
        // Clean geometric lightning bolt
        final p = Path()
          ..moveTo(13.2 * s, 3 * s)
          ..lineTo(5.5 * s, 13 * s)
          ..lineTo(11.6 * s, 13 * s)
          ..lineTo(10.8 * s, 21 * s)
          ..lineTo(18.5 * s, 11 * s)
          ..lineTo(12.4 * s, 11 * s)
          ..close();
        if (active) canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        break;

      case NavIconKind.radar:
        // Concentric radar rings + sweep line + center dot
        canvas.drawCircle(Offset(12 * s, 12 * s), 8.5 * s, stroke);
        canvas.drawCircle(Offset(12 * s, 12 * s), 4.5 * s, stroke);
        canvas.drawLine(
          Offset(12 * s, 12 * s),
          Offset(17.5 * s, 6.5 * s),
          stroke,
        );
        canvas.drawCircle(
          Offset(12 * s, 12 * s),
          1.4 * s,
          Paint()..color = color,
        );
        break;

      case NavIconKind.award:
        // Minimal medal circle + ribbons
        canvas.drawCircle(Offset(12 * s, 9 * s), 5.5 * s, active ? fill : Paint()..color = Colors.transparent);
        canvas.drawCircle(Offset(12 * s, 9 * s), 5.5 * s, stroke);
        final ribbons = Path()
          ..moveTo(8.5 * s, 13.5 * s)
          ..lineTo(7.2 * s, 21 * s)
          ..lineTo(12 * s, 18.2 * s)
          ..lineTo(16.8 * s, 21 * s)
          ..lineTo(15.5 * s, 13.5 * s);
        canvas.drawPath(ribbons, stroke);
        break;

      case NavIconKind.insights:
        // Ascending smooth trend line
        final p = Path()
          ..moveTo(4 * s, 17 * s)
          ..lineTo(9 * s, 11.5 * s)
          ..lineTo(13.5 * s, 14.5 * s)
          ..lineTo(20 * s, 7 * s);
        canvas.drawPath(p, stroke);
        final arrow = Path()
          ..moveTo(15.5 * s, 7 * s)
          ..lineTo(20 * s, 7 * s)
          ..lineTo(20 * s, 11.5 * s);
        canvas.drawPath(arrow, stroke);
        break;

      case NavIconKind.pro:
        // Crisp geometric diamond
        final p = Path()
          ..moveTo(7 * s, 5 * s)
          ..lineTo(17 * s, 5 * s)
          ..lineTo(21 * s, 10 * s)
          ..lineTo(12 * s, 20 * s)
          ..lineTo(3 * s, 10 * s)
          ..close();
        if (active) canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        canvas.drawLine(
          Offset(3 * s, 10 * s),
          Offset(21 * s, 10 * s),
          stroke,
        );
        break;

      case NavIconKind.settings:
        // Minimal rounded gear / sliders
        canvas.drawCircle(Offset(12 * s, 12 * s), 3.1 * s, stroke);
        const teeth = 8;
        final path = Path();
        for (int i = 0; i < teeth * 2; i++) {
          final a = (i * math.pi) / teeth;
          final r = (i.isEven ? 8.6 : 6.6) * s;
          final pt = Offset(
            12 * s + math.cos(a) * r,
            12 * s + math.sin(a) * r,
          );
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        if (active) canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _NavIconPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.color != color ||
      oldDelegate.active != active;
}
