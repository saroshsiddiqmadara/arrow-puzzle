import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/levels.dart';
import 'mascots.dart';
import 'theme.dart';

/// A collectible-style progress medallion for a world card.
///
/// The outer ring fills as the world is cleared, the emblem sits in a recessed
/// disc inside it, and a state badge (play / done / lock) clips onto the rim.
class WorldMedallion extends StatelessWidget {
  const WorldMedallion({
    super.key,
    required this.world,
    required this.cleared,
    required this.unlocked,
    this.size = 60,
  });

  final World world;
  final int cleared;
  final bool unlocked;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = unlocked ? world.accent : AppColors.muted;
    final tint = unlocked
        ? world.accent
        : Color.lerp(world.accent, AppColors.muted, 0.62)!;
    final progress = (cleared / 100).clamp(0.0, 1.0);
    final done = unlocked && cleared >= 100;
    final inProgress = unlocked && !done;

    final badgeIcon = done
        ? Icons.check_rounded
        : unlocked
        ? Icons.play_arrow_rounded
        : Icons.lock_rounded;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: inProgress ? 0.28 : 0.10),
                    blurRadius: inProgress ? 12 : 6,
                    spreadRadius: inProgress ? 1 : 0,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _RingPainter(
                value: progress,
                color: tint,
                track: tint.withValues(alpha: unlocked ? 0.15 : 0.22),
                complete: done,
                dashed: !unlocked,
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.all(size * 0.115),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white,
                      unlocked
                          ? Color.lerp(Colors.white, tint, 0.14)!
                          : Color.lerp(AppColors.surface, tint, 0.10)!,
                    ],
                  ),
                  border: Border.all(
                    color: tint.withValues(alpha: unlocked ? 0.18 : 0.26),
                  ),
                ),
                child: ClipOval(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        Mascots.portrait(world.index),
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                      ),
                      if (!unlocked)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.surface.withValues(alpha: 0.45),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (done)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accent.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: size * 0.36,
              height: size * 0.36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: unlocked ? accent : AppColors.surface,
                border: Border.all(
                  color: unlocked
                      ? AppColors.surface
                      : tint.withValues(alpha: 0.45),
                  width: 2,
                ),
              ),
              child: Icon(
                badgeIcon,
                size: size * 0.23,
                color: unlocked ? Colors.white : tint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.color,
    required this.track,
    required this.complete,
    this.dashed = false,
  });

  final double value;
  final Color color;
  final Color track;
  final bool complete;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.075;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - stroke) / 2,
    );

    if (dashed) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = track;
      const dashes = 12;
      final step = math.pi * 2 / dashes;
      for (var i = 0; i < dashes; i++) {
        canvas.drawArc(rect, -math.pi / 2 + i * step, step * 0.52, false, paint);
      }
      return;
    }

    canvas.drawCircle(
      rect.center,
      rect.width / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );

    if (value <= 0) return;

    final filled = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = complete
          ? null
          : SweepGradient(
              startAngle: 0,
              endAngle: math.pi * 2,
              colors: [color.withValues(alpha: 0.55), color],
            ).createShader(rect)
      ..color = color;

    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, filled);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.complete != complete ||
      old.dashed != dashed;
}
