import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../branding.dart';

/// Animated splash + real loading progress.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key, required this.progress, required this.label});

  final ValueListenable<double> progress;
  final ValueListenable<String> label;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..forward();

  late final Animation<double> _title = CurvedAnimation(
    parent: _ctl,
    curve: const Interval(0.65, 1.0, curve: Curves.easeOut),
  );

  late final String _tip = kTips[math.Random().nextInt(kTips.length)];

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101820),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 3),
            SizedBox(
              width: 220,
              height: 170,
              child: CustomPaint(painter: _LogoPainter(_ctl)),
            ),
            const SizedBox(height: 20),
            FadeTransition(
              opacity: _title,
              child: Column(
                children: [
                  const Text(
                    kGameName,
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    kTagline,
                    style: TextStyle(
                      fontSize: 14,
                      letterSpacing: 1,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(flex: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: ValueListenableBuilder<double>(
                valueListenable: widget.progress,
                builder: (_, v, __) => TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: v),
                  duration: const Duration(milliseconds: 300),
                  builder: (_, shown, __) => ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: shown,
                      minHeight: 8,
                      backgroundColor: Colors.white12,
                      color: Colors.cyanAccent,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<String>(
              valueListenable: widget.label,
              builder: (_, l, __) => Text(
                l,
                style: const TextStyle(fontSize: 14, color: Colors.white70),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                _tip,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.white38),
              ),
            ),
            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }
}

/// Five neon blocks dropping into a stack, one after another.
class _LogoPainter extends CustomPainter {
  _LogoPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  static const List<double> _widths = [150, 130, 112, 118, 92];
  static const List<double> _offsets = [0, 8, -6, 4, -2];
  static const double _blockH = 26;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final paint = Paint();
    for (var i = 0; i < _widths.length; i++) {
      final p = math.min(1.0, math.max(0.0, (t.value - i * 0.13) / 0.18));
      if (p <= 0) continue;
      final ease = 1.0 - math.pow(1 - p, 3).toDouble();
      final y = size.height - (i + 1) * _blockH - (1 - ease) * 160;
      paint.color = HSLColor.fromAHSL(p, 200 + i * 22.0, 0.7, 0.58).toColor();
      canvas.drawRect(
        Rect.fromLTWH(
          cx - _widths[i] / 2 + _offsets[i],
          y,
          _widths[i],
          _blockH - 3,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LogoPainter oldDelegate) => false;
}
