import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/arrow.dart';
import '../game/game_controller.dart';
import '../game/puzzle_generator.dart';
import '../game/shapes.dart';
import '../services/feedback_service.dart';
import '../services/sound_service.dart';
import 'theme.dart';

/// Two shades per direction: colour still carries information — every up
/// arrow is blue, every right arrow warm — while the board looks varied.
const Map<ArrowDir, List<Color>> _kDirectionColors = {
  ArrowDir.up: [Color(0xFF3B6FD8), Color(0xFF2B7FB8)],
  ArrowDir.right: [Color(0xFFE0663F), Color(0xFFC9496F)],
  ArrowDir.down: [Color(0xFFD98A1F), Color(0xFF8A4DA8)],
  ArrowDir.left: [Color(0xFF2E9A6B), Color(0xFF2B8E9E)],
};

Color arrowColorFor(Arrow arrow) =>
    _kDirectionColors[arrow.dir]![arrow.id % 2];

/// A single arrow, drawn pointing up and rotated into place.
class ArrowGlyph extends StatelessWidget {
  const ArrowGlyph({
    super.key,
    required this.dir,
    required this.color,
    required this.size,
    this.cracked = false,
    this.chipped = false,
    this.doubleHeaded = false,
  });

  final ArrowDir dir;
  final Color color;
  final double size;

  /// A cracked arrow: always shows a hairline fracture, then a broken one.
  final bool cracked;

  /// A cracked arrow after its first tap: duller, with a visible fracture.
  final bool chipped;

  /// Shows a second head at the base so the backwards exit reads.
  final bool doubleHeaded;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: dir.angle,
      child: CustomPaint(
        size: Size.square(size),
        painter: _ArrowPainter(
          chipped ? Color.lerp(color, AppColors.muted, 0.45)! : color,
          cracked: cracked,
          chipped: chipped,
          doubleHeaded: doubleHeaded,
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(
    this.color, {
    this.cracked = false,
    this.chipped = false,
    this.doubleHeaded = false,
  });

  final Color color;
  final bool cracked;
  final bool chipped;
  final bool doubleHeaded;


  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final cx = size.width / 2;
    final path = _arrowPath(cx, s);

    // Contact shadow so the piece sits on the tile.
    final shadow = Paint()
      ..color = AppColors.ink.withValues(alpha: 0.18)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.05);
    canvas.save();
    canvas.translate(0, s * 0.045);
    canvas.drawPath(path, shadow);
    canvas.restore();

    // Glossy body: bright top, solid middle, shaded tip and base.
    final body = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(color, Colors.white, 0.45)!,
          Color.lerp(color, Colors.white, 0.10)!,
          color,
          Color.lerp(color, Colors.black, 0.18)!,
        ],
        stops: const [0.0, 0.28, 0.62, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, body);

    // Darker rim, drawn as a stroke of the same shape with rounded joins.
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.055
      ..strokeJoin = StrokeJoin.round
      ..color = Color.lerp(color, Colors.black, 0.34)!.withValues(alpha: 0.85);
    canvas.drawPath(path, rim);

    // Specular streak across the head.
    final shine = Paint()..color = Colors.white.withValues(alpha: 0.5);
    final shinePath = Path()
      ..moveTo(cx - s * 0.16, s * 0.42)
      ..quadraticBezierTo(cx - s * 0.02, s * 0.20, cx + s * 0.12, s * 0.36)
      ..quadraticBezierTo(cx + s * 0.02, s * 0.28, cx - s * 0.12, s * 0.46)
      ..close();
    canvas.drawPath(shinePath, shine);

    if (doubleHeaded) {
      final tail = Path()
        ..moveTo(cx - s * 0.13, s * 0.82)
        ..lineTo(cx + s * 0.13, s * 0.82)
        ..lineTo(cx, s * 1.0)
        ..close();
      canvas.drawPath(tail, Paint()..color = Color.lerp(color, Colors.white, 0.25)!);
      canvas.drawPath(
        tail,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.045
          ..color = Color.lerp(color, Colors.black, 0.4)!,
      );
    }

    if (cracked) {
      // A small fracture bolt reads at any size, unlike a hairline.
      final crack = Path()
        ..moveTo(cx + s * 0.05, s * 0.16)
        ..lineTo(cx - s * 0.12, s * 0.44)
        ..lineTo(cx - s * 0.01, s * 0.44)
        ..lineTo(cx - s * 0.07, s * 0.66)
        ..lineTo(cx + s * 0.12, s * 0.36)
        ..lineTo(cx + s * 0.01, s * 0.36)
        ..close();
      if (chipped) {
        canvas.drawPath(
          crack,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.09
            ..strokeJoin = StrokeJoin.round
            ..color = Colors.white.withValues(alpha: 0.8),
        );
      }
      canvas.drawPath(
        crack,
        Paint()
          ..color = chipped
              ? AppColors.ink.withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.95),
      );
      canvas.drawPath(
        crack,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.022
          ..strokeJoin = StrokeJoin.round
          ..color = AppColors.ink.withValues(alpha: 0.45),
      );
    }
  }

  Path _arrowPath(double cx, double s) {
    final shaft = s * 0.135;
    final head = s * 0.315;
    return Path()
      ..moveTo(cx - shaft, s * 0.86)
      ..lineTo(cx + shaft, s * 0.86)
      ..lineTo(cx + shaft, s * 0.52)
      ..lineTo(cx + head, s * 0.52)
      ..lineTo(cx, s * 0.13)
      ..lineTo(cx - head, s * 0.52)
      ..lineTo(cx - shaft, s * 0.52)
      ..close();
  }

  @override
  bool shouldRepaint(_ArrowPainter old) =>
      old.color != color ||
      old.cracked != cracked ||
      old.chipped != chipped ||
      old.doubleHeaded != doubleHeaded;
}

/// The playfield: arrows, exit animation, shake on a blocked tap, hint pulse.
class BoardView extends StatefulWidget {
  const BoardView({
    super.key,
    required this.game,
    required this.onBlocked,
    this.interactive = true,
  });

  final GameController game;
  final VoidCallback onBlocked;
  final bool interactive;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with TickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.game.hintId != null) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant BoardView old) {
    super.didUpdateWidget(old);
    if (widget.game.mistakes > old.game.mistakes) {
      _shake.forward(from: 0);
    }
    if (widget.game.hintId != null && old.game.hintId == null) {
      _pulse.repeat(reverse: true);
    } else if (widget.game.hintId == null && old.game.hintId != null) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _handleTap(Arrow arrow) {
    if (!widget.interactive) return;
    final result = widget.game.tapArrow(arrow);
    switch (result) {
      case TapResult.escaped:
        FeedbackService.tap();
        SoundService.play(Sfx.slide);
        return;
      case TapResult.chipped:
        FeedbackService.tap();
        SoundService.play(Sfx.bump);
        return;
      case TapResult.ignored:
        return;
      case TapResult.blocked:
        break;
    }

    FeedbackService.bump();
    SoundService.play(Sfx.bump);
    widget.onBlocked();
    if (widget.game.lives == 0) {
      Future.delayed(const Duration(milliseconds: 620), () {
        widget.game.lose();
      });
    }
    Future.delayed(
      const Duration(milliseconds: 380),
      widget.game.clearBlockedHighlight,
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final mask = game.puzzle.mask;
    final shaped = mask != null && !mask.isFull;

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = math.min(constraints.maxWidth, constraints.maxHeight);
          final cell = side / game.size;

          return AnimatedBuilder(
            animation: _shake,
            builder: (context, child) {
              final t = _shake.value;
              final dx = math.sin(t * math.pi * 7) * 9 * (1 - t);
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: SizedBox.square(
              dimension: side,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(cell * 0.5),
                        border: Border.all(
                          color: shaped
                              ? AppColors.line.withValues(alpha: 0.5)
                              : AppColors.line,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.ink.withValues(alpha: 0.06),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _GridPainter(
                        size: game.size,
                        color: AppColors.line.withValues(alpha: 0.85),
                        mask: mask,
                      ),
                    ),
                  ),
                  for (final stone in game.stones)
                    Positioned(
                      left: stone.col * cell,
                      top: stone.row * cell,
                      width: cell,
                      height: cell,
                      child: _StoneTile(cell: cell),
                    ),
                  for (final arrow in game.arrows)
                    Positioned(
                      left: arrow.col * cell,
                      top: arrow.row * cell,
                      width: cell,
                      height: cell,
                      child: _BoardArrow(
                        arrow: arrow,
                        game: game,
                        pulse: _pulse,
                        onTap: () => _handleTap(arrow),
                      ),
                    ),
                  for (final arrow in game.flying)
                    Positioned(
                      left: arrow.col * cell,
                      top: arrow.row * cell,
                      width: cell,
                      height: cell,
                      child: _EscapeArrow(
                        key: ValueKey(arrow.id),
                        arrow: arrow,
                        cell: cell,
                        boardSize: side,
                        onDone: () => game.finishFlight(arrow),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BoardArrow extends StatelessWidget {
  const _BoardArrow({
    required this.arrow,
    required this.game,
    required this.pulse,
    required this.onTap,
  });

  final Arrow arrow;
  final GameController game;
  final Animation<double> pulse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final blocked = game.blockedId == arrow.id;
    final hinted = game.hintId == arrow.id;
    final chipped = game.isChipped(arrow);
    final base = arrowColorFor(arrow);
    final color = blocked ? AppColors.danger : base;

    Widget glyph = ArrowGlyph(
      dir: arrow.dir,
      color: color,
      size: 24,
      cracked: arrow.isCracked,
      chipped: chipped,
      doubleHeaded: arrow.isDoubleHeaded,
    );

    if (hinted) {
      glyph = AnimatedBuilder(
        animation: pulse,
        builder: (context, child) =>
            Transform.scale(scale: 1 + 0.12 * pulse.value, child: child),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: base.withValues(alpha: 0.18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: ArrowGlyph(
              dir: arrow.dir,
              color: base,
              size: 24,
              cracked: arrow.isCracked,
              chipped: chipped,
              doubleHeaded: arrow.isDoubleHeaded,
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: FractionallySizedBox(
          widthFactor: chipped ? 0.54 : 0.62,
          heightFactor: chipped ? 0.54 : 0.62,
          child: FittedBox(child: glyph),
        ),
      ),
    );
  }
}

/// An inert block: arrows never pass it and it never leaves the board.
class _StoneTile extends StatelessWidget {
  const _StoneTile({required this.cell});

  final double cell;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.74,
          heightFactor: 0.74,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF8D8F98),
              borderRadius: BorderRadius.circular(cell * 0.22),
              border: Border.all(
                color: const Color(0xFF6C6E77),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.16),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                Icons.circle,
                size: cell * 0.10,
                color: const Color(0xFF6C6E77),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slides an arrow out along its own direction, then reports completion.
class _EscapeArrow extends StatefulWidget {
  const _EscapeArrow({
    super.key,
    required this.arrow,
    required this.cell,
    required this.boardSize,
    required this.onDone,
  });

  final Arrow arrow;
  final double cell;
  final double boardSize;
  final VoidCallback onDone;

  @override
  State<_EscapeArrow> createState() => _EscapeArrowState();
}

class _EscapeArrowState extends State<_EscapeArrow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..addStatusListener(_handleStatus);
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInCubic,
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onDone();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final arrow = widget.arrow;
    final ahead = PuzzleGenerator.cellsAhead(
      arrow,
      (widget.boardSize / widget.cell).round(),
    );
    final distance = (ahead + 1.9) * widget.cell;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, child) {
          final t = _curve.value;
          return Transform.translate(
            offset: Offset(
              arrow.dir.dc * distance * t,
              arrow.dir.dr * distance * t,
            ),
            child: Opacity(opacity: (1 - t).clamp(0.0, 1.0), child: child),
          );
        },
        child: Center(
          child: FractionallySizedBox(
            widthFactor: 0.62,
            heightFactor: 0.62,
            child: FittedBox(
              child: ArrowGlyph(
                dir: arrow.dir,
                color: arrowColorFor(arrow),
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({required this.size, required this.color, this.mask});

  final int size;
  final Color color;
  final BoardMask? mask;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final cell = canvasSize.width / size;
    final radius = Radius.circular(cell * 0.22);
    final inset = cell * 0.045;

    final cells = <({int row, int col})>[];
    if (mask != null && !mask!.isFull) {
      for (final info in mask!.cells) {
        cells.add((row: info.row, col: info.col));
      }
    } else {
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          cells.add((row: r, col: c));
        }
      }
    }

    final tileShadow = Paint()
      ..color = AppColors.ink.withValues(alpha: 0.05)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.06);
    final tileFill = Paint()..color = Colors.white.withValues(alpha: 0.85);
    final tileEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;

    for (final c in cells) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          c.col * cell + inset,
          c.row * cell + inset,
          cell - inset * 2,
          cell - inset * 2,
        ),
        radius,
      );
      canvas.save();
      canvas.translate(0, cell * 0.02);
      canvas.drawRRect(rect, tileShadow);
      canvas.restore();
      canvas.drawRRect(rect, tileFill);
      canvas.drawRRect(rect, tileEdge);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.size != size ||
      old.color != color ||
      old.mask?.signature != mask?.signature;
}

/// Hearts row used above the board.
class LivesRow extends StatelessWidget {
  const LivesRow({super.key, required this.lives, required this.max});

  final int lives;
  final int max;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < max; i++)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: _HeartIcon(alive: i < lives),
          ),
      ],
    );
  }
}

class _HeartIcon extends StatefulWidget {
  const _HeartIcon({required this.alive});

  final bool alive;

  @override
  State<_HeartIcon> createState() => _HeartIconState();
}

class _HeartIconState extends State<_HeartIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake;

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
  }

  @override
  void didUpdateWidget(covariant _HeartIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.alive && !widget.alive) {
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final t = _shake.value;
        final dx = _shake.isAnimating
            ? math.sin(t * math.pi * 6) * 5.0 * (1 - t)
            : 0.0;
        return Transform.translate(
          offset: Offset(dx, 0),
          child: child,
        );
      },
      child: AnimatedScale(
        scale: widget.alive ? 1 : 0.86,
        duration: const Duration(milliseconds: 220),
        child: Icon(
          widget.alive ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          size: 20,
          color: widget.alive ? AppColors.accent : AppColors.muted,
        ),
      ),
    );
  }
}

/// Star triplet for the win card.
class StarsRow extends StatelessWidget {
  const StarsRow({super.key, required this.stars, this.size = 30});

  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Icon(
              i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: i < stars ? AppColors.gold : AppColors.line,
            ),
          ),
      ],
    );
  }
}
