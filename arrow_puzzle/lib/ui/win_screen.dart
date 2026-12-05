import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../game/arrow.dart';
import '../game/game_controller.dart';
import '../game/shapes.dart';
import '../services/app_state.dart';
import '../services/feedback_service.dart';
import '../services/sound_service.dart';
import 'board_view.dart';
import 'mascots.dart';
import 'theme.dart';

/// Full-screen "level completed" celebration: sunburst backdrop, confetti,
/// the solved board on a card, and one big next button.
class WinScreen extends StatefulWidget {
  const WinScreen({
    super.key,
    required this.game,
    required this.accent,
    required this.onNext,
    required this.nextLabel,
    this.nextSubtitle,
    required this.onReplay,
    required this.onMain,
    this.reward,
  });

  final GameController game;
  final Color accent;
  final VoidCallback onNext;
  final String nextLabel;
  final String? nextSubtitle;
  final VoidCallback onReplay;
  final VoidCallback onMain;
  final LevelReward? reward;

  @override
  State<WinScreen> createState() => _WinScreenState();
}

class _WinScreenState extends State<WinScreen> {
  final GlobalKey _shotKey = GlobalKey();
  bool _sharing = false;

  /// Renders the current win screen to a PNG and hands it to the share sheet.
  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final boundary =
          _shotKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.4);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/arrow-girls-${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);

      final label = widget.game.spec.isDaily
          ? 'Daily challenge cleared'
          : 'Level ${widget.game.spec.number} cleared';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text:
              '$label — ${widget.game.stars}/3 stars in '
              'Arrow Girls: Beauty Puzzle',
          subject: 'Arrow Girls: Beauty Puzzle',
          sharePositionOrigin: _shareOrigin(),
        ),
      );
      SoundService.play(Sfx.tap);
    } catch (_) {
      // A dismissed or failed share should never break the celebration.
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Rect? _shareOrigin() {
    final box = _shotKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final origin = box.localToGlobal(Offset.zero);
    return Rect.fromCenter(
      center: origin + box.size.center(Offset.zero),
      width: 1,
      height: 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final accent = widget.accent;
    final onNext = widget.onNext;
    final nextLabel = widget.nextLabel;
    final nextSubtitle = widget.nextSubtitle;
    final onReplay = widget.onReplay;
    final onMain = widget.onMain;
    final reward = widget.reward;

    final backdrop = Color.lerp(accent, AppColors.ink, 0.22)!;
    final deep = Color.lerp(accent, AppColors.ink, 0.52)!;
    final coins = reward?.coins ?? 0;
    final hints = reward?.hints ?? 0;

    return RepaintBoundary(
      key: _shotKey,
      child: Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [backdrop, deep],
                ),
              ),
            ),
          ),
          const Positioned.fill(child: _Sunburst()),
          Positioned.fill(
            child: SafeArea(
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 6, 22, 14),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final cardSide = math
                            .min(box.maxWidth - 26, box.maxHeight * 0.40)
                            .clamp(140.0, 320.0);
                        return Column(
                          children: [
                            Row(
                              children: [
                                _CastAvatar(
                                  index: AppState.instance.equippedCast >= 0
                                      ? AppState.instance.equippedCast
                                      : game.spec.number + game.spec.world,
                                ),
                                const Spacer(),
                                _RoundButton(
                                  icon: Icons.ios_share_rounded,
                                  onTap: _sharing ? null : _share,
                                ),
                                const SizedBox(width: 8),
                                _RoundButton(
                                  icon: Icons.replay_rounded,
                                  onTap: onReplay,
                                ),
                              ],
                            ),
                            Text(
                              'Level completed!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.0,
                                height: 1.05,
                                color: Colors.white,
                                shadows: [
                                  Shadow(
                                    color: AppColors.ink.withValues(
                                      alpha: 0.22,
                                    ),
                                    blurRadius: 14,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            StarsRow(stars: game.stars, size: 24),
                            Expanded(
                              child: Center(
                                child: _BoardCard(
                                  side: cardSide,
                                  arrows: game.puzzle.arrows,
                                  boardSize: game.size,
                                  mask: game.puzzle.mask,
                                ),
                              ),
                            ),
                            if (coins > 0 || hints > 0) ...[
                              _RewardRow(
                                coins: coins,
                                hints: hints,
                                newBest: reward?.newBest ?? false,
                              ),
                              const SizedBox(height: 12),
                            ],
                            _NextPill(
                              label: nextLabel,
                              subtitle: nextSubtitle,
                              onTap: onNext,
                            ),
                            const SizedBox(height: 4),
                            TextButton(
                              onPressed: () {
                                FeedbackService.button();
                                SoundService.play(Sfx.tap);
                                onMain();
                              },
                              child: Text(
                                'Main',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const Positioned.fill(child: _Confetti()),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// Alternating light wedges radiating from the middle, like a party backdrop.
class _CastAvatar extends StatelessWidget {
  const _CastAvatar({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    const side = 54.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SizedBox(
        width: side,
        height: side,
        child: ClipOval(
          child: Image.asset(
            Mascots.cast(index),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}

class _Sunburst extends StatelessWidget {
  const _Sunburst();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(painter: _SunburstPainter(), size: Size.infinite),
    );
  }
}

class _SunburstPainter extends CustomPainter {
  static const int _rays = 26;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.42);
    final radius = size.longestSide * 1.3;
    final light = Paint()..color = Colors.white.withValues(alpha: 0.055);
    final step = math.pi * 2 / _rays;

    for (var i = 0; i < _rays; i += 2) {
      final start = i * step;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(start) * radius,
          center.dy + math.sin(start) * radius,
        )
        ..lineTo(
          center.dx + math.cos(start + step) * radius,
          center.dy + math.sin(start + step) * radius,
        )
        ..close();
      canvas.drawPath(path, light);
    }
  }

  @override
  bool shouldRepaint(_SunburstPainter oldDelegate) => false;
}

/// The white card holding a still picture of the board that was just cleared.
class _BoardCard extends StatelessWidget {
  const _BoardCard({
    required this.side,
    required this.arrows,
    required this.boardSize,
    required this.mask,
  });

  final double side;
  final List<Arrow> arrows;
  final int boardSize;
  final BoardMask? mask;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: side,
      height: side,
      padding: EdgeInsets.all(side * 0.11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(side * 0.14),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.22),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: _SolvedBoard(arrows: arrows, boardSize: boardSize, mask: mask),
    );
  }
}

class _SolvedBoard extends StatelessWidget {
  const _SolvedBoard({
    required this.arrows,
    required this.boardSize,
    required this.mask,
  });

  final List<Arrow> arrows;
  final int boardSize;
  final BoardMask? mask;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cell = box.maxWidth / boardSize;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _TilesPainter(boardSize: boardSize, mask: mask),
              ),
            ),
            for (final arrow in arrows)
              Positioned(
                left: arrow.col * cell,
                top: arrow.row * cell,
                width: cell,
                height: cell,
                child: Center(
                  child: ArrowGlyph(
                    dir: arrow.dir,
                    color: arrowColorFor(arrow),
                    size: cell * 0.66,
                    cracked: arrow.isCracked,
                    doubleHeaded: arrow.isDoubleHeaded,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TilesPainter extends CustomPainter {
  _TilesPainter({required this.boardSize, this.mask});

  final int boardSize;
  final BoardMask? mask;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / boardSize;
    final radius = Radius.circular(cell * 0.22);
    final inset = cell * 0.06;
    final fill = Paint()..color = AppColors.paper;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.line;

    final cells = <({int row, int col})>[];
    if (mask != null && !mask!.isFull) {
      for (final info in mask!.cells) {
        cells.add((row: info.row, col: info.col));
      }
    } else {
      for (var r = 0; r < boardSize; r++) {
        for (var c = 0; c < boardSize; c++) {
          cells.add((row: r, col: c));
        }
      }
    }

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
      canvas.drawRRect(rect, fill);
      canvas.drawRRect(rect, edge);
    }
  }

  @override
  bool shouldRepaint(_TilesPainter old) =>
      old.boardSize != boardSize || old.mask?.signature != mask?.signature;
}

/// Endless drifting confetti over the whole screen.
class _Confetti extends StatefulWidget {
  const _Confetti();

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Ribbon> _ribbons;

  static const _palette = [
    Color(0xFFFF7FA8),
    Color(0xFFFFD43B),
    Color(0xFF7BD88F),
    Color(0xFFFFFFFF),
    Color(0xFF8ED8FF),
    Color(0xFFFFB067),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();

    final rng = math.Random(7);
    _ribbons = List.generate(58, (i) {
      return _Ribbon(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        speed: 0.10 + rng.nextDouble() * 0.22,
        sway: 0.01 + rng.nextDouble() * 0.03,
        phase: rng.nextDouble() * math.pi * 2,
        spin: (rng.nextDouble() - 0.5) * 7,
        width: 5 + rng.nextDouble() * 6,
        height: 8 + rng.nextDouble() * 9,
        color: _palette[i % _palette.length],
        round: i % 4 == 0,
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
        builder: (context, _) => CustomPaint(
          painter: _ConfettiPainter(
            ribbons: _ribbons,
            progress: _controller.value,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _Ribbon {
  const _Ribbon({
    required this.x,
    required this.y,
    required this.speed,
    required this.sway,
    required this.phase,
    required this.spin,
    required this.width,
    required this.height,
    required this.color,
    required this.round,
  });

  final double x;
  final double y;
  final double speed;
  final double sway;
  final double phase;
  final double spin;
  final double width;
  final double height;
  final Color color;
  final bool round;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.ribbons, required this.progress});

  final List<_Ribbon> ribbons;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final r in ribbons) {
      final t = (r.y + progress * r.speed * 6) % 1.0;
      final drift = math.sin(progress * math.pi * 2 * 2 + r.phase) * r.sway;
      final x = ((r.x + drift) % 1.0) * size.width;
      final y = t * (size.height + 80) - 40;
      final angle = r.spin * progress * math.pi * 2 + r.phase;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      paint.color = r.color.withValues(alpha: 0.92);
      if (r.round) {
        canvas.drawCircle(Offset.zero, r.width * 0.45, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: r.width,
              height: r.height,
            ),
            Radius.circular(r.width * 0.4),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.progress != progress;
}

class _RewardRow extends StatelessWidget {
  const _RewardRow({
    required this.coins,
    required this.hints,
    required this.newBest,
  });

  final int coins;
  final int hints;
  final bool newBest;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (coins > 0)
          _Chip(icon: Icons.monetization_on_rounded, label: '+$coins'),
        if (coins > 0 && hints > 0) const SizedBox(width: 8),
        if (hints > 0) _Chip(icon: Icons.lightbulb_rounded, label: '+$hints'),
        if (newBest) ...[
          if (coins > 0 || hints > 0) const SizedBox(width: 8),
          const _Chip(icon: Icons.bolt_rounded, label: 'Best'),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _NextPill extends StatelessWidget {
  const _NextPill({
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final String label;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(36),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.26),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          color: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          borderRadius: BorderRadius.circular(36),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              FeedbackService.button();
              SoundService.play(Sfx.tap);
              onTap();
            },
            child: SizedBox(
              height: 74,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: AppColors.ink,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color.lerp(
                            Theme.of(context).colorScheme.primary,
                            AppColors.ink,
                            0.15,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.18),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap == null
            ? null
            : () {
                FeedbackService.button();
                SoundService.play(Sfx.tap);
                onTap!();
              },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 20, color: Colors.white),
        ),
      ),
    );
  }
}
