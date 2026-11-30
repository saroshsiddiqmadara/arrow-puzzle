import 'package:flutter/material.dart';

import '../game/shapes.dart';
import 'theme.dart';

/// A tiny silhouette of a board shape, used on cards and headers.
class ShapePreview extends StatelessWidget {
  const ShapePreview({
    super.key,
    required this.shape,
    this.size = 42,
    this.color = AppColors.ink,
    this.background,
  });

  final BoardShape shape;
  final double size;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _ShapePreviewPainter(
          mask: BoardMask.of(shape, 9),
          color: color,
          background: background,
        ),
      ),
    );
  }
}

class _ShapePreviewPainter extends CustomPainter {
  _ShapePreviewPainter({
    required this.mask,
    required this.color,
    this.background,
  });

  final BoardMask mask;
  final Color color;
  final Color? background;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.shortestSide / mask.size;
    if (background != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(cell * 0.9),
        ),
        Paint()..color = background!,
      );
    }
    final paint = Paint()..color = color;
    final inset = cell * 0.16;
    for (final cellInfo in mask.cells) {
      final rect = Rect.fromLTWH(
        cellInfo.col * cell + inset,
        cellInfo.row * cell + inset,
        cell - inset * 2,
        cell - inset * 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.22)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ShapePreviewPainter old) =>
      old.mask.shape != mask.shape ||
      old.color != color ||
      old.background != background;
}
