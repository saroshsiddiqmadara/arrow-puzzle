import 'dart:math' as math;

/// Board silhouettes used on milestone levels.
enum BoardShape { full, heart, crown, skull, diamond, cross, ring, star }

extension BoardShapeInfo on BoardShape {
  String get label => switch (this) {
    BoardShape.full => 'Full board',
    BoardShape.heart => 'Heart',
    BoardShape.crown => 'Crown',
    BoardShape.skull => 'Skull',
    BoardShape.diamond => 'Diamond',
    BoardShape.cross => 'Cross',
    BoardShape.ring => 'Ring',
    BoardShape.star => 'Star',
  };

  String get blurb => switch (this) {
    BoardShape.full => 'A clean square of arrows.',
    BoardShape.heart => 'A board with a heartbeat.',
    BoardShape.crown => 'Royal lanes and sharp points.',
    BoardShape.skull => 'Hollow eyes, tight paths.',
    BoardShape.diamond => 'Cut corners, clear lanes.',
    BoardShape.cross => 'Four arms, one way out.',
    BoardShape.ring => 'A loop with a hole in the middle.',
    BoardShape.star => 'Five points of pure patience.',
  };
}

/// Which cells of a square board actually hold arrows.
///
/// Cells outside the mask stay empty, so an arrow can still fly over them on
/// its way out of the board. Masks are generated from normalised coordinates
/// and cached by shape + size.
class BoardMask {
  BoardMask._(this.shape, this.size, this._cells, this.count);

  final BoardShape shape;
  final int size;
  final List<List<bool>> _cells;
  final int count;

  static final Map<String, BoardMask> _cache = {};

  factory BoardMask.of(BoardShape shape, int size) {
    final key = '${shape.name}:$size';
    final cached = _cache[key];
    if (cached != null) return cached;

    final cells = List.generate(size, (_) => List.filled(size, false));
    var count = 0;
    if (shape == BoardShape.full) {
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          cells[r][c] = true;
          count++;
        }
      }
    } else {
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          final x = (c + 0.5) / size * 2 - 1;
          final y = 1 - (r + 0.5) / size * 2;
          if (_inside(shape, x, y)) {
            cells[r][c] = true;
            count++;
          }
        }
      }
    }

    final mask = BoardMask._(shape, size, cells, count);
    _cache[key] = mask;
    return mask;
  }

  bool at(int row, int col) {
    if (row < 0 || col < 0 || row >= size || col >= size) return false;
    return _cells[row][col];
  }

  bool get isFull => count == size * size;

  String get signature => '${shape.name}$size';

  Iterable<MaskCell> get cells sync* {
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (_cells[r][c]) yield MaskCell(r, c);
      }
    }
  }

  static bool _inside(BoardShape shape, double x, double y) {
    switch (shape) {
      case BoardShape.full:
        return true;
      case BoardShape.heart:
        final xx = x * 1.34;
        final yy = y * 1.08 + 0.04;
        if (yy > 0.62 && x.abs() < 0.1) return false;
        final base = xx * xx + yy * yy - 1;
        return base * base * base - xx * xx * yy * yy * yy <= 0;
      case BoardShape.diamond:
        return x.abs() + y.abs() <= 1.03;
      case BoardShape.cross:
        return (x.abs() <= 0.34 && y.abs() <= 1) ||
            (y.abs() <= 0.34 && x.abs() <= 1);
      case BoardShape.ring:
        final r = math.sqrt(x * x + y * y);
        return r >= 0.52 && r <= 1.01;
      case BoardShape.crown:
        if (y >= -0.98 && y <= -0.32 && x.abs() <= 0.99) return true;
        const peaks = [
          [-0.82, 0.62, 0.30],
          [-0.42, 0.98, 0.28],
          [0.0, 1.04, 0.32],
          [0.42, 0.98, 0.28],
          [0.82, 0.62, 0.30],
        ];
        for (final peak in peaks) {
          final xc = peak[0];
          final apex = peak[1];
          final half = peak[2];
          if (y < -0.32 || y > apex) continue;
          final t = (y + 0.32) / (apex + 0.32);
          if ((x - xc).abs() <= half * (1 - t)) return true;
        }
        return false;
      case BoardShape.skull:
        final cranium =
            math.pow(x / 0.94, 2) + math.pow((y - 0.2) / 0.78, 2) <= 1;
        final jaw = y <= -0.28 && y >= -0.98 && x.abs() <= 0.54;
        if (!cranium && !jaw) return false;
        final eye =
            math.pow((x - 0.36) / 0.25, 2) +
                math.pow((y - 0.34) / 0.24, 2) <=
            1;
        final eye2 =
            math.pow((x + 0.36) / 0.25, 2) +
                math.pow((y - 0.34) / 0.24, 2) <=
            1;
        final nose = y <= -0.02 && y >= -0.3 && x.abs() <= 0.11;
        return !eye && !eye2 && !nose;
      case BoardShape.star:
        return _insideStar(x, y);
    }
  }

  static bool _insideStar(double x, double y) {
    final vertices = <math.Point<double>>[];
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? 1.02 : 0.44;
      final angle = math.pi / 2 + i * math.pi / 5;
      vertices.add(
        math.Point(math.cos(angle) * radius, math.sin(angle) * radius),
      );
    }
    var inside = false;
    for (var i = 0, j = vertices.length - 1; i < vertices.length; j = i++) {
      final a = vertices[i];
      final b = vertices[j];
      final intersects =
          (a.y > y) != (b.y > y) &&
          x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x;
      if (intersects) inside = !inside;
    }
    return inside;
  }
}

class MaskCell {
  const MaskCell(this.row, this.col);

  final int row;
  final int col;
}
