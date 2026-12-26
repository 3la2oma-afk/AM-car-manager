import 'package:flutter/material.dart';

/// عمود مجسّم بقمة مائلة، مقسّم إلى طبقات ملوّنة من الأسفل إلى الأعلى.
class PrismBar extends StatelessWidget {
  const PrismBar({super.key, required this.height, required this.parts});

  final double height;
  final List<(double, Color)> parts;

  static const double depth = 12;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutBack,
        builder: (context, t, _) => CustomPaint(
          size: Size(52, height + depth * 2),
          painter: _PrismPainter(height * t, parts),
        ),
      );
}

class _PrismPainter extends CustomPainter {
  _PrismPainter(this.height, this.parts);

  final double height;
  final List<(double, Color)> parts;

  Color _shade(Color c, double amount) => Color.lerp(
      c, amount > 0 ? Colors.white : Colors.black, amount.abs())!;

  void _face(Canvas canvas, List<Offset> points, Color color) {
    final path = Path()..addPolygon(points, true);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.6),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    const depth = PrismBar.depth;
    const rise = depth * 0.6; // ميل الوجه الجانبي
    const slant = 9.0; // ميل القمة
    final front = size.width - depth;
    final base = size.height;

    // القاعدة المائلة
    _face(canvas, [
      Offset(0, base - rise),
      Offset(front, base - rise),
      Offset(size.width, base - rise * 2),
      Offset(depth, base - rise * 2),
    ], Colors.black12);

    final total = parts.fold<double>(0, (s, p) => s + p.$1);
    final shown = parts.where((p) => p.$1 > 0).toList();
    if (shown.isEmpty) return;

    var bottom = base - rise;
    for (var i = 0; i < shown.length; i++) {
      final (value, color) = shown[i];
      final top = bottom - height * value / total;
      final lean = i == shown.length - 1 ? slant : 0.0;
      _face(canvas, [
        Offset(0, bottom),
        Offset(front, bottom),
        Offset(front, top - lean),
        Offset(0, top),
      ], color);
      _face(canvas, [
        Offset(front, bottom),
        Offset(size.width, bottom - rise),
        Offset(size.width, top - lean - rise),
        Offset(front, top - lean),
      ], _shade(color, -0.3));
      if (i == shown.length - 1) {
        _face(canvas, [
          Offset(0, top),
          Offset(front, top - lean),
          Offset(size.width, top - lean - rise),
          Offset(depth, top - rise),
        ], _shade(color, 0.35));
      }
      bottom = top;
    }
  }

  @override
  bool shouldRepaint(_PrismPainter old) =>
      old.height != height || old.parts != parts;
}
