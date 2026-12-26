import 'dart:math';

import 'package:flutter/material.dart';

/// مبلغ الخزان الممتلئ الافتراضي بالليرة الجديدة.
const int defaultTankFull = 20000;

/// يتضاعف إذا تجاوزه أعلى شهر.
num tankCapacity(num highest, num full) {
  var capacity = full;
  while (capacity > 0 && highest > capacity) {
    capacity *= 2;
  }
  return capacity;
}

double tankLevel(num total, num highest, num full) {
  if (total <= 0 || full <= 0) return 0;
  return (total / tankCapacity(highest, full)).clamp(0.03, 1.0).toDouble();
}

/// خزان وقود يمتلئ بطبقات ملوّنة من الأسفل.
/// [level] نسبة الامتلاء من 0 إلى 1، و[parts] قيم الطبقات.
class FuelTank extends StatelessWidget {
  const FuelTank({
    super.key,
    required this.level,
    required this.parts,
    required this.outline,
  });

  final double level;
  final List<(double, Color)> parts;
  final Color outline;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        // يرتفع من المستوى السابق إلى الجديد بالتدريج
        tween: Tween(begin: 0, end: level),
        duration: const Duration(milliseconds: 1800),
        curve: Curves.easeInOut,
        builder: (context, value, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size(84, 128),
              painter: _TankPainter(value, value * 3, parts, outline),
            ),
            Text('${(value * 100).round()}%',
                style: const TextStyle(fontSize: 12)),
          ],
        ),
      );
}

class _TankPainter extends CustomPainter {
  _TankPainter(this.level, this.t, this.parts, this.outline);

  final double level;
  final double t;
  final List<(double, Color)> parts;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const top = 20.0;
    final body = Path()
      ..moveTo(4, top + 10)
      ..quadraticBezierTo(4, top, 14, top)
      ..lineTo(w - 26, top)
      ..lineTo(w - 4, top + 22)
      ..lineTo(w - 4, h - 12)
      ..quadraticBezierTo(w - 4, h - 2, w - 14, h - 2)
      ..lineTo(14, h - 2)
      ..quadraticBezierTo(4, h - 2, 4, h - 12)
      ..close();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..color = outline;

    canvas.drawPath(body, Paint()..color = outline.withValues(alpha: 0.08));

    // السائل داخل حدود الخزان
    canvas.save();
    canvas.clipPath(body);
    final total = parts.fold<double>(0, (s, p) => s + max(0.0, p.$1));
    if (total > 0 && level > 0) {
      final full = (h - 2 - top) * level.clamp(0.0, 1.0);
      final surface = h - 2 - full;
      var bottom = h;
      final shown = parts.where((p) => p.$1 > 0).toList();
      for (var i = 0; i < shown.length; i++) {
        final (value, color) = shown[i];
        final edge = (i == shown.length - 1)
            ? surface
            : min(bottom, h - 2) - full * value / total;
        final layer = Path()..moveTo(0, bottom);
        for (var x = 0.0; x <= w; x += 4) {
          final wave = i == shown.length - 1
              ? sin(x / w * 2 * pi + t * 4 * pi) * 2.5
              : 0.0;
          layer.lineTo(x, edge + wave);
        }
        layer
          ..lineTo(w, edge)
          ..lineTo(w, bottom)
          ..close();
        canvas.drawPath(layer, Paint()..color = color);
        bottom = edge;
      }
    }
    // لمعة
    canvas.drawRect(Rect.fromLTWH(11, top, 8, h),
        Paint()..color = Colors.white.withValues(alpha: 0.22));
    canvas.restore();

    // علامات القياس
    for (var i = 1; i < 4; i++) {
      final y = h - 2 - (h - 2 - top) * i / 4;
      canvas.drawLine(Offset(w - 16, y), Offset(w - 6, y),
          line..strokeWidth = 1.5);
    }
    canvas.drawPath(body, line..strokeWidth = 2.5);
    // المقبض
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(14, 6, 30, 14), const Radius.circular(6)),
      line..strokeWidth = 4,
    );
    // الفوهة والغطاء
    final cap = Paint()..color = outline;
    canvas.drawPath(
      Path()
        ..addPolygon([
          Offset(w - 24, top - 2),
          Offset(w - 15, top - 11),
          Offset(w - 3, top + 1),
          Offset(w - 12, top + 10),
        ], true),
      cap,
    );
  }

  @override
  bool shouldRepaint(_TankPainter old) =>
      old.level != level || old.outline != outline || old.parts != parts;
}
