import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/sound_service.dart';

/// A speech bubble that pops out of a mascot and types its line once,
/// character by character.
///
/// The bubble fades and scales in over 220ms, waits [typeDelay], reveals the
/// text a glyph at a time, then either holds and fades out on its own or, with
/// [autoDismiss] false, stays until the parent rebuilds it.
class MascotBubble extends StatefulWidget {
  const MascotBubble({
    super.key,
    required this.text,
    required this.accent,
    required this.onDone,
    this.maxWidth = 236,
    this.hold = const Duration(milliseconds: 2400),
    this.typeSpeed = const Duration(milliseconds: 48),
    this.typeDelay = const Duration(milliseconds: 420),
    this.autoDismiss = true,
    this.tailInset = 20,
    this.textSize = 14.5,
  });

  final String text;
  final Color accent;
  final VoidCallback onDone;
  final double maxWidth;
  final Duration hold;
  final Duration typeSpeed;
  final Duration typeDelay;
  final bool autoDismiss;

  /// Distance from the bubble's right edge to the tail.
  final double tailInset;
  final double textSize;

  @override
  State<MascotBubble> createState() => _MascotBubbleState();
}

class _MascotBubbleState extends State<MascotBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter;
  Timer? _typeTimer;
  Timer? _holdTimer;
  int _shown = 0;
  bool _leaving = false;

  static const Color _ink = Color(0xFF1E222B);

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _enter.forward();
    SoundService.play(Sfx.bubble);
    _holdTimer = Timer(widget.typeDelay, _startTyping);
  }

  /// A beat after the bubble lands, so the pop reads before the text starts.
  void _startTyping() {
    if (!mounted) return;
    _typeTimer = Timer.periodic(widget.typeSpeed, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_shown >= widget.text.length) {
        timer.cancel();
        if (widget.autoDismiss) {
          _holdTimer = Timer(widget.hold, _dismiss);
        }
        return;
      }
      setState(() => _shown++);
    });
  }

  Future<void> _dismiss() async {
    if (_leaving || !mounted) return;
    _leaving = true;
    await _enter.reverse();
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _typeTimer?.cancel();
    _holdTimer?.cancel();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shownText = widget.text.substring(
      0,
      math.min(_shown, widget.text.length),
    );
    final typing = _shown < widget.text.length;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _enter,
        builder: (context, child) {
          final t = Curves.easeOutCubic.transform(_enter.value);
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * 8),
              child: Transform.scale(
                scale: 0.88 + 0.12 * t,
                alignment: Alignment.bottomCenter,
                child: child,
              ),
            ),
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Padding(
              padding: EdgeInsets.only(right: widget.tailInset),
              child: CustomPaint(
                size: const Size(16, 9),
                painter: _TailPainter(_ink, widget.accent),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.maxWidth),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                decoration: BoxDecoration(
                  color: _ink,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: widget.accent.withValues(alpha: 0.40),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: shownText,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: widget.textSize,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                      ),
                      if (typing)
                        TextSpan(
                          text: '\u258f',
                          style: TextStyle(
                            color: widget.accent,
                            fontSize: widget.textSize,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  _TailPainter(this.fill, this.accent);

  final Color fill;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2 + 2, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = accent.withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_TailPainter old) =>
      old.fill != fill || old.accent != accent;
}

/// The world mascot as a small circular avatar.
class MascotAvatar extends StatelessWidget {
  const MascotAvatar({
    super.key,
    required this.asset,
    required this.accent,
    this.size = 44,
  });

  final String asset;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: accent.withValues(alpha: 0.12),
        border: Border.all(color: accent.withValues(alpha: 0.45), width: 2),
      ),
      child: ClipOval(
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
