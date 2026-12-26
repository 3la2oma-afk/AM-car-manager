import 'dart:math';

import 'package:flutter/material.dart';

/// سيارة الشعار تدخل وتشفّط حول الاسم ثم تقف، فيكتمل الشعار الأصلي.
class DriftingLogo extends StatefulWidget {
  const DriftingLogo({super.key});

  @override
  State<DriftingLogo> createState() => _DriftingLogoState();
}

// قياسات الصور بوحدات الشعار الأصلي (369×400)
const double _s = 300 / 369;
const Offset _origin = Offset(10, 17);
const Size _carSize = Size(335 * _s, 156 * _s);
const Size _nameSize = Size(227 * _s, 119 * _s);
const Offset _carHome = Offset(10 + 184.5 * _s, 17 + 191 * _s);
const Offset _nameHome = Offset(10 + 181.5 * _s, 17 + 325.5 * _s);
const Offset _center = Offset(160, 190);
const double _rx = 108, _ry = 122;
const double _small = 0.46;

class _Pose {
  const _Pose(this.position, this.scale, this.facing, this.tilt);
  final Offset position;
  final double scale;
  final double facing; // 1 نحو اليسار، -1 نحو اليمين
  final double tilt;
}

_Pose _pose(double t) {
  if (t < 0.16) {
    final p = Curves.easeOut.transform(t / 0.16);
    return _Pose(
        Offset(460 - (460 - _center.dx) * p, _center.dy + _ry), _small, 1, 0.1);
  }
  if (t < 0.68) {
    final p = (t - 0.16) / 0.52;
    final a = pi / 2 + p * 3 * pi;
    final facing = (sin(a) * 3).clamp(-1.0, 1.0).toDouble();
    return _Pose(
      _center + Offset(_rx * cos(a), _ry * sin(a)),
      _small,
      facing,
      0.22 * cos(a) + 0.1,
    );
  }
  final p = Curves.easeInOut.transform(((t - 0.68) / 0.18).clamp(0.0, 1.0));
  return _Pose(
    Offset.lerp(_center - const Offset(0, _ry), _carHome, p)!,
    _small + (1 - _small) * p,
    -1 + 2 * p,
    0.1 * (1 - p),
  );
}

class _DriftingLogoState extends State<DriftingLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3500),
  )..forward();

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  Widget _at(Offset center, Size size, Widget child) => Positioned(
        left: center.dx - size.width / 2,
        top: center.dy - size.height / 2,
        width: size.width,
        height: size.height,
        child: child,
      );

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 320,
          height: 360,
          child: AnimatedBuilder(
            animation: _run,
            builder: (context, _) {
              final t = _run.value;
              final pose = _pose(t);
              final settle = Curves.easeInOut
                  .transform(((t - 0.68) / 0.18).clamp(0.0, 1.0));
              final full = ((t - 0.86) / 0.14).clamp(0.0, 1.0);

              final name = _at(
                Offset.lerp(_center, _nameHome, settle)!,
                _nameSize * (0.82 + 0.18 * settle),
                Opacity(
                  opacity: (t / 0.2).clamp(0.0, 1.0),
                  child: Image.asset('splash_name.png', fit: BoxFit.fill),
                ),
              );
              final car = _at(
                pose.position,
                _carSize * pose.scale,
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..rotateZ(pose.tilt * pose.facing)
                    ..scale(pose.facing, 1.0),
                  child: Image.asset('splash_car.png', fit: BoxFit.fill),
                ),
              );
              // في أعلى المدار تمر السيارة خلف الاسم
              final behind = pose.position.dy < _center.dy;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: Opacity(
                      opacity: 1 - full,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: _SmokePainter(t)),
                          ),
                          if (behind) ...[car, name] else ...[name, car],
                        ],
                      ),
                    ),
                  ),
                  if (full > 0)
                    Positioned(
                      left: _origin.dx,
                      top: _origin.dy,
                      width: 300,
                      height: 400 * _s,
                      child: Opacity(
                        opacity: full,
                        child: Image.asset('logo_splash.png', fit: BoxFit.fill),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );
}

/// أثر الدواليب والدخان خلف السيارة.
class _SmokePainter extends CustomPainter {
  _SmokePainter(this.t);

  final double t;

  Offset _wheel(double time, double side) {
    final pose = _pose(time);
    final width = _carSize.width * pose.scale;
    return pose.position + Offset(side * width * pose.facing, width * 0.19);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (t > 0.8) return;
    const step = 0.008;
    for (final side in [0.12, 0.36]) {
      for (var time = max(0.0, t - 0.22); time + step <= t; time += step) {
        final fade = 1 - (t - time) / 0.22;
        canvas.drawLine(
          _wheel(time, side),
          _wheel(time + step, side),
          Paint()
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..color = Colors.black.withValues(alpha: 0.4 * fade),
        );
      }
    }
    for (var i = 1; i <= 14; i++) {
      final time = t - i * 0.012;
      if (time < 0) break;
      final jitter = Offset(sin(i * 12.9) * 8, cos(i * 7.3) * 8);
      canvas.drawCircle(
        _wheel(time, 0.34) + jitter,
        5 + i * 1.2,
        Paint()..color = Colors.white.withValues(alpha: 0.22 * (1 - i / 15)),
      );
    }
  }

  @override
  bool shouldRepaint(_SmokePainter old) => old.t != t;
}
