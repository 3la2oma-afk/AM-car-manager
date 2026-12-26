import 'dart:math';

import 'package:flutter/material.dart';

/// سيارة تشفّط حول اسم التطبيق وتترك أثر الدواليب والدخان.
class DriftingName extends StatefulWidget {
  const DriftingName({super.key, required this.carColor});

  final Color carColor;

  @override
  State<DriftingName> createState() => _DriftingNameState();
}

class _DriftingNameState extends State<DriftingName>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..forward();

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 320,
        height: 290,
        child: AnimatedBuilder(
          animation: _run,
          builder: (context, child) => CustomPaint(
            painter: _DriftPainter(_run.value, widget.carColor),
            child: child,
          ),
          child: const Center(
            child: Text(
              'A.M\nكار مانجر',
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontSize: 38,
                height: 1.4,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ),
      );
}

class _DriftPainter extends CustomPainter {
  _DriftPainter(this.t, this.color);

  final double t;
  final Color color;

  static const double _rx = 126, _ry = 108;
  static const double _turns = 1.8;
  static const double _slide = 0.6; // زاوية انزلاق المؤخرة

  double _angle(double time) =>
      -pi / 2 + Curves.easeInOutSine.transform(time) * 2 * pi * _turns;

  Offset _position(Size size, double a) =>
      size.center(Offset.zero) + Offset(_rx * cos(a), _ry * sin(a));

  /// اتجاه مقدمة السيارة: مماس المسار مع ميل نحو الداخل.
  double _heading(double a) => atan2(_ry * cos(a), -_rx * sin(a)) + _slide;

  Offset _wheel(Size size, double time, double side) {
    final a = _angle(time);
    final h = _heading(a);
    return _position(size, a) +
        Offset(cos(h), sin(h)) * -15 +
        Offset(-sin(h), cos(h)) * side;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // أثر الدواليب
    const step = 0.006;
    for (final side in [-11.0, 11.0]) {
      for (var time = max(0.0, t - 0.4); time + step <= t; time += step) {
        final fade = 1 - (t - time) / 0.4;
        canvas.drawLine(
          _wheel(size, time, side),
          _wheel(size, time + step, side),
          Paint()
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..color = Colors.black.withValues(alpha: 0.35 * fade),
        );
      }
    }
    // الدخان
    for (var i = 1; i <= 14; i++) {
      final time = t - i * 0.014;
      if (time < 0) break;
      final jitter = Offset(sin(i * 12.9) * 7, cos(i * 7.3) * 7);
      for (final side in [-11.0, 11.0]) {
        canvas.drawCircle(
          _wheel(size, time, side) + jitter,
          4 + i * 1.1,
          Paint()..color = Colors.white.withValues(alpha: 0.2 * (1 - i / 15)),
        );
      }
    }

    final a = _angle(t);
    final position = _position(size, a);
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.rotate(_heading(a));
    _car(canvas);
    canvas.restore();
  }

  void _car(Canvas canvas) {
    void box(double x, double y, double w, double h, double r, Color c) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        Paint()..color = c,
      );
    }

    const dark = Color(0xFF111111);
    // الدواليب
    for (final x in [-20.0, 9.0]) {
      box(x, -17, 12, 6, 2, dark);
      box(x, 11, 12, 6, 2, dark);
    }
    box(-27, -14, 54, 28, 10, color); // الهيكل
    box(-13, -11, 27, 22, 6, const Color(0xFF17324F)); // الزجاج
    box(-7, -10, 14, 20, 4, color); // السقف
    box(-29, -12, 4, 24, 1, dark); // الجناح الخلفي
    box(23, -11, 4, 6, 2, const Color(0xFFFFF3B0)); // الأضواء
    box(23, 5, 4, 6, 2, const Color(0xFFFFF3B0));
    box(-26, -11, 2, 5, 1, Colors.redAccent);
    box(-26, 6, 2, 5, 1, Colors.redAccent);
  }

  @override
  bool shouldRepaint(_DriftPainter old) => old.t != t || old.color != color;
}
