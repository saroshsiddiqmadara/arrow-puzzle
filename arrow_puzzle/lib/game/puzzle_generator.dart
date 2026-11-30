import 'dart:math';

import 'arrow.dart';
import 'shapes.dart';

/// Builds boards that are guaranteed to be clearable.
///
/// Boards are laid down in reverse removal order: cells nearest the middle are
/// placed first, border cells last. Every arrow is given a direction whose ray
/// to the edge is still empty when it is placed, so removing arrows in the
/// opposite order always works. Removing an arrow only frees space, so any
/// legal order clears the board too.
class PuzzleGenerator {
  const PuzzleGenerator._();

  static final Map<String, Puzzle> _cache = {};

  static Puzzle generate({
    required int size,
    required int seed,
    BoardMask? mask,
  }) {
    final effective = mask != null && mask.isFull ? null : mask;
    final key = '$size:$seed:${effective?.signature ?? 'full'}';
    final cached = _cache[key];
    if (cached != null) return cached;

    var puzzle = _build(size: size, seed: seed, mask: effective);
    // The construction is exact; this is cheap insurance against a regression.
    for (
      var retry = 1;
      retry <= 3 && !isSolvable(puzzle.arrows, size);
      retry++
    ) {
      puzzle = _build(size: size, seed: seed + retry * 7919, mask: effective);
    }

    if (_cache.length > 120) _cache.clear();
    _cache[key] = puzzle;
    return puzzle;
  }

  static Puzzle _build({
    required int size,
    required int seed,
    BoardMask? mask,
  }) {
    final random = Random(seed);

    final cells = <_Cell>[];
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (mask != null && !mask.at(r, c)) continue;
        cells.add(_Cell(r, c, _ring(r, c, size), random.nextDouble()));
      }
    }
    // Largest ring first: the centre is placed on an empty board, and every
    // later cell still has an empty lane toward the nearest border.
    cells.sort((a, b) {
      final ring = b.ring.compareTo(a.ring);
      if (ring != 0) return ring;
      return a.tieBreak.compareTo(b.tieBreak);
    });

    final occupied = List.generate(size, (_) => List.filled(size, false));
    final arrows = <Arrow>[];
    var id = 0;

    for (final cell in cells) {
      final options = <ArrowDir>[
        for (final dir in ArrowDir.values)
          if (_clear(cell.row, cell.col, dir, occupied, size)) dir,
      ];

      final dir = options.isEmpty
          ? _fallbackDirection(cell.row, cell.col, occupied, size)
          : options[random.nextInt(options.length)];

      occupied[cell.row][cell.col] = true;
      arrows.add(Arrow(id: id++, row: cell.row, col: cell.col, dir: dir));
    }

    arrows.shuffle(random);
    return Puzzle(size: size, arrows: arrows, mask: mask);
  }

  static int _ring(int r, int c, int size) {
    final vertical = min(r, size - 1 - r);
    final horizontal = min(c, size - 1 - c);
    return min(vertical, horizontal);
  }

  /// True when the cells between (row, col) and the edge are all empty.
  static bool _clear(
    int row,
    int col,
    ArrowDir dir,
    List<List<bool>> occupied,
    int size,
  ) {
    var r = row + dir.dr;
    var c = col + dir.dc;
    while (r >= 0 && r < size && c >= 0 && c < size) {
      if (occupied[r][c]) return false;
      r += dir.dr;
      c += dir.dc;
    }
    return true;
  }

  /// Direction with the longest empty run; the only arrow that can pick it is
  /// the outermost one, so this never happens in practice.
  static ArrowDir _fallbackDirection(
    int row,
    int col,
    List<List<bool>> occupied,
    int size,
  ) {
    var best = ArrowDir.up;
    var bestRun = -1;
    for (final dir in ArrowDir.values) {
      var run = 0;
      var r = row + dir.dr;
      var c = col + dir.dc;
      while (r >= 0 && r < size && c >= 0 && c < size && !occupied[r][c]) {
        run++;
        r += dir.dr;
        c += dir.dc;
      }
      if (run > bestRun) {
        bestRun = run;
        best = dir;
      }
    }
    return best;
  }

  static List<List<bool>> occupancyFrom(List<Arrow> arrows, int size) {
    final grid = List.generate(size, (_) => List.filled(size, false));
    for (final a in arrows) {
      grid[a.row][a.col] = true;
    }
    return grid;
  }

  /// True when every cell between [arrow] and the board edge is empty.
  static bool canExit(Arrow arrow, List<List<bool>> occupied, int size) {
    var r = arrow.row + arrow.dir.dr;
    var c = arrow.col + arrow.dir.dc;
    while (r >= 0 && r < size && c >= 0 && c < size) {
      if (occupied[r][c]) return false;
      r += arrow.dir.dr;
      c += arrow.dir.dc;
    }
    return true;
  }

  /// How many cells lie between [arrow] and the edge, in its direction.
  static int cellsAhead(Arrow arrow, int size) => switch (arrow.dir) {
    ArrowDir.up => arrow.row,
    ArrowDir.down => size - 1 - arrow.row,
    ArrowDir.left => arrow.col,
    ArrowDir.right => size - 1 - arrow.col,
  };

  static bool isSolvable(List<Arrow> arrows, int size) {
    final occupied = occupancyFrom(arrows, size);
    final remaining = List.of(arrows);

    var removedAny = true;
    while (removedAny) {
      removedAny = false;
      for (final arrow in List.of(remaining)) {
        if (canExit(arrow, occupied, size)) {
          occupied[arrow.row][arrow.col] = false;
          remaining.remove(arrow);
          removedAny = true;
        }
      }
    }
    return remaining.isEmpty;
  }

  /// Every arrow that could leave right now, in a stable top-left order.
  static List<Arrow> escapable(List<Arrow> arrows, int size) {
    final occupied = occupancyFrom(arrows, size);
    return arrows.where((a) => canExit(a, occupied, size)).toList();
  }
}

class _Cell {
  const _Cell(this.row, this.col, this.ring, this.tieBreak);

  final int row;
  final int col;
  final int ring;
  final double tieBreak;
}
