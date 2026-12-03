import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Lightweight confetti burst for the win overlay. No external package needed.
class WinConfettiOverlay extends StatefulWidget {
  const WinConfettiOverlay({super.key, required this.accent});

  final Color accent;

  @override
  State<WinConfettiOverlay> createState() => _WinConfettiOverlayState();
}

class _WinConfettiOverlayState extends State<WinConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..forward();

    final rng = math.Random(42);
    final colors = [
      widget.accent,
      AppColors.gold,
      AppColors.success,
      AppColors.ink,
      widget.accent.withValues(alpha: 0.7),
    ];

    _particles = List.generate(44, (i) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * 1.9;
      final speed = 260 + rng.nextDouble() * 420;
      return _Particle(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        size: 5 + rng.nextDouble() * 6,
        rotationSpeed: (rng.nextDouble() - 0.5) * 10,
        color: colors[i % colors.length],
        isCircle: i % 3 == 0,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _ConfettiPainter(
              particles: _particles,
              progress: _controller.value,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _Particle {
  const _Particle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.rotationSpeed,
    required this.color,
    required this.isCircle,
  });

  final double vx;
  final double vy;
  final double size;
  final double rotationSpeed;
  final Color color;
  final bool isCircle;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.particles, required this.progress});

  final List<_Particle> particles;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress >= 1.0) return;
    final t = progress * 2.2; // seconds
    const gravity = 520.0;
    final origin = Offset(size.width * 0.5, size.height * 0.42);
    final alpha = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);

    for (final p in particles) {
      final dx = p.vx * t;
      final dy = p.vy * t + 0.5 * gravity * t * t;
      final pos = origin + Offset(dx, dy);
      if (pos.dy > size.height + 20) continue;

      final paint = Paint()..color = p.color.withValues(alpha: alpha);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.rotationSpeed * t);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size * 1.4,
              height: p.size * 0.75,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
