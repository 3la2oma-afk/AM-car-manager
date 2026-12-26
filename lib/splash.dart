import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

/// صوت المحرك عند الدخول، ويمكن إيقافه من الإعدادات.
bool entrySound = true;

/// شاشة الدخول: عدّاد سيارة يدور حول الشعار ثم يظهر الترحيب.
class SplashView extends StatefulWidget {
  const SplashView({super.key, required this.accent});

  final Color accent;

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  )..forward();

  AudioPlayer? _player;

  @override
  void initState() {
    super.initState();
    if (entrySound) _playEngine();
  }

  Future<void> _playEngine() async {
    try {
      final player = _player = AudioPlayer();
      await player.play(AssetSource('engine.wav'));
    } catch (_) {
      // الصوت إضافة فقط؛ لا يوقف فتح التطبيق.
    }
  }

  @override
  void dispose() {
    _player?.dispose().ignore();
    _run.dispose();
    super.dispose();
  }

  double _part(double from, double to, [Curve curve = Curves.easeOut]) =>
      curve.transform(((_run.value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.2),
            radius: 1.1,
            colors: [Color(0xFF1B4C7E), Color(0xFF071726)],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _run,
            builder: (context, _) {
              final logo = _part(0.0, 0.08);
              final drive = _part(0.0, 0.32, Curves.easeOutBack);
              final sweep = _part(0.15, 0.75, Curves.easeInOutCubic);
              final title = _part(0.6, 0.78);
              final slogan = _part(0.72, 0.88);
              return Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: 360,
                    height: 560,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 340,
                          height: 340,
                          child: CustomPaint(
                            painter: _GaugePainter(sweep, widget.accent),
                            child: Center(
                              child: Opacity(
                                opacity: logo,
                                child: Transform.translate(
                                  // دخول سريع من اليمين ثم فرملة
                                  offset: Offset(420 * (1 - drive), 0),
                                  child: Image.asset('logo_splash.png',
                                      width: 172),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Opacity(
                          opacity: title,
                          child: Transform.translate(
                            offset: Offset(0, 18 * (1 - title)),
                            child: const Text(
                              'أهلاً بك',
                              style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        Opacity(
                          opacity: slogan,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'سيارتك بتحبك… بس بتحب مصرياتك أكتر! 💸🤣',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 15, color: Colors.white70),
                            ),
                          ),
                        ),
                        const SizedBox(height: 26),
                        SizedBox(
                          width: 190,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: _run.value,
                              minHeight: 6,
                              backgroundColor: Colors.white12,
                              color: widget.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.sweep, this.accent);

  final double sweep;
  final Color accent;

  static const double _start = pi * 0.75, _span = pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 14;
    final arc = Rect.fromCircle(center: center, radius: radius);
    Paint stroke(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;

    canvas.drawArc(arc, _start, _span, false, stroke(Colors.white12, 9));
    if (sweep > 0) {
      // توهج ثم القوس نفسه
      canvas.drawArc(
          arc,
          _start,
          _span * sweep,
          false,
          stroke(accent.withValues(alpha: 0.45), 18)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      canvas.drawArc(arc, _start, _span * sweep, false, stroke(accent, 9));
    }
    for (var i = 0; i <= 40; i++) {
      final f = i / 40;
      final a = _start + _span * f;
      final direction = Offset(cos(a), sin(a));
      final long = i % 5 == 0;
      canvas.drawLine(
        center + direction * (radius - 14),
        center + direction * (radius - (long ? 28 : 21)),
        stroke(f <= sweep ? Colors.white : Colors.white24, long ? 3 : 1.5),
      );
    }
    // رأس المؤشر
    final a = _start + _span * sweep;
    final tip = center + Offset(cos(a), sin(a)) * radius;
    canvas.drawCircle(
        tip,
        12,
        Paint()
          ..color = accent.withValues(alpha: 0.6)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawCircle(tip, 7, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.sweep != sweep || old.accent != accent;
}
