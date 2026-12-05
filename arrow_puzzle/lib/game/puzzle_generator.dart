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
///
/// Stones are placed first and marked occupied for the whole build, so no
/// arrow is ever given a lane that a stone permanently blocks.
class PuzzleGenerator {
  const PuzzleGenerator._();

  static final Map<String, Puzzle> _cache = {};

  static Puzzle generate({
    required int size,
    required int seed,
    BoardMask? mask,
    double difficulty = 0.7,
    int stones = 0,
    bool cracked = false,
    bool doubleHeaded = false,
  }) {
    final effective = mask != null && mask.isFull ? null : mask;
    final bump = difficulty.toStringAsFixed(2);
    final key =
        '$size:$seed:$bump:${effective?.signature ?? 'full'}:'
        '$stones:${cracked ? 1 : 0}:${doubleHeaded ? 1 : 0}';
    final cached = _cache[key];
    if (cached != null) return cached;

    var puzzle = _build(
      size: size,
      seed: seed,
      mask: effective,
      difficulty: difficulty,
      stoneCount: stones,
      cracked: cracked,
      doubleHeaded: doubleHeaded,
    );
    // The construction is exact; this is cheap insurance against a regression.
    for (
      var retry = 1;
      retry <= 3 && !isSolvable(puzzle.arrows, size, stones: puzzle.stones);
      retry++
    ) {
      puzzle = _build(
        size: size,
        seed: seed + retry * 7919,
        mask: effective,
        difficulty: difficulty,
        stoneCount: stones,
        cracked: cracked,
        doubleHeaded: doubleHeaded,
      );
    }

    if (_cache.length > 120) _cache.clear();
    _cache[key] = puzzle;
    return puzzle;
  }

  static Puzzle _build({
    required int size,
    required int seed,
    BoardMask? mask,
    double difficulty = 0.7,
    int stoneCount = 0,
    bool cracked = false,
    bool doubleHeaded = false,
  }) {
    final random = Random(seed);

    final cells = <_Cell>[];
    final mid = (size - 1) / 2;
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (mask != null && !mask.at(r, c)) continue;
        // Within one ring, walk clockwise. Placing neighbours in a run keeps
        // "point along the ring" an open direction while it is laid down, and
        // that is exactly the direction that later becomes blocked, so the
        // finished board opens with few obvious moves instead of a whole
        // free-arrow perimeter.
        final angle = atan2(r - mid, c - mid);
        cells.add(_Cell(r, c, _ring(r, c, size), angle));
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
    final stones = <Stone>[];
    if (stoneCount > 0 && cells.length > stoneCount + 6) {
      final candidates = List.of(cells)..shuffle(random);
      final blocked = List.generate(size, (_) => List.filled(size, false));
      for (final cell in candidates) {
        if (stones.length >= stoneCount) break;
        blocked[cell.row][cell.col] = true;
        if (_stonesLeaveEveryCellAnExit(blocked, mask, size)) {
          stones.add(Stone(cell.row, cell.col));
          occupied[cell.row][cell.col] = true;
        } else {
          blocked[cell.row][cell.col] = false;
        }
      }
    }
    final stoneCells = {
      for (final stone in stones) '${stone.row}:${stone.col}',
    };

    final arrows = <Arrow>[];
    var id = 0;

    for (final cell in cells) {
      if (stoneCells.contains('${cell.row}:${cell.col}')) continue;
      final options = <ArrowDir>[
        for (final dir in ArrowDir.values)
          if (_clear(cell.row, cell.col, dir, occupied, size)) dir,
      ];

      final dir = options.isEmpty
          ? _fallbackDirection(cell.row, cell.col, occupied, size)
          : _choose(
              options,
              cell.row,
              cell.col,
              occupied,
              size,
              random,
              difficulty,
            );

      occupied[cell.row][cell.col] = true;
      arrows.add(Arrow(id: id++, row: cell.row, col: cell.col, dir: dir));
    }

    arrows.shuffle(random);
    _assignKinds(arrows, cracked: cracked, doubleHeaded: doubleHeaded, random: random);

    return Puzzle(size: size, arrows: arrows, mask: mask, stones: stones);
  }

  /// Gives a slice of the arrows a special behaviour. Both kinds only ever add
  /// options or delay a removal, so the board's solvability is untouched.
  static void _assignKinds(
    List<Arrow> arrows, {
    required bool cracked,
    required bool doubleHeaded,
    required Random random,
  }) {
    final order = List.of(arrows)..shuffle(random);
    var cursor = 0;
    if (cracked) {
      final count = (arrows.length * 0.18).round().clamp(1, arrows.length);
      for (var i = 0; i < count && cursor < order.length; i++, cursor++) {
        final a = order[cursor];
        arrows[arrows.indexOf(a)] = a.withKind(ArrowKind.cracked);
      }
    }
    if (doubleHeaded) {
      final count = (arrows.length * 0.10).round().clamp(1, arrows.length);
      for (var i = 0; i < count && cursor < order.length; i++, cursor++) {
        final a = order[cursor];
        arrows[arrows.indexOf(a)] = a.withKind(ArrowKind.doubleHeaded);
      }
    }
  }

  /// True when every still-open cell has at least one direction free of stones,
  /// so no arrow can be permanently trapped.
  static bool _stonesLeaveEveryCellAnExit(
    List<List<bool>> blocked,
    BoardMask? mask,
    int size,
  ) {
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (mask != null && !mask.at(r, c)) continue;
        if (blocked[r][c]) continue;
        var open = false;
        for (final dir in ArrowDir.values) {
          if (_clear(r, c, dir, blocked, size)) {
            open = true;
            break;
          }
        }
        if (!open) return false;
      }
    }
    return true;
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

  /// Picks a direction among those that are clear right now.
  ///
  /// Every clear direction keeps the board solvable (the reverse of the build
  /// order always works), so this is free choice — and it is where difficulty
  /// comes from. A direction with a long empty run will have the most cells
  /// filled in front of it later, so that arrow stays blocked for longer and
  /// the player has fewer obvious moves. [difficulty] is how often we take
  /// that longest-run option instead of a random one.
  static ArrowDir _choose(
    List<ArrowDir> options,
    int row,
    int col,
    List<List<bool>> occupied,
    int size,
    Random random,
    double difficulty,
  ) {
    if (options.length == 1 || random.nextDouble() >= difficulty) {
      return options[random.nextInt(options.length)];
    }
    var best = options.first;
    var bestRun = -1;
    for (final dir in options) {
      final run = _openRun(row, col, dir, occupied, size);
      if (run > bestRun) {
        bestRun = run;
        best = dir;
      }
    }
    return best;
  }

  /// Number of empty cells between (row, col) and the edge in [dir].
  static int _openRun(
    int row,
    int col,
    ArrowDir dir,
    List<List<bool>> occupied,
    int size,
  ) {
    var run = 0;
    var r = row + dir.dr;
    var c = col + dir.dc;
    while (r >= 0 && r < size && c >= 0 && c < size && !occupied[r][c]) {
      run++;
      r += dir.dr;
      c += dir.dc;
    }
    return run;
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
      final run = _openRun(row, col, dir, occupied, size);
      if (run > bestRun) {
        bestRun = run;
        best = dir;
      }
    }
    return best;
  }

  static List<List<bool>> occupancyFrom(
    List<Arrow> arrows,
    int size, {
    List<Stone> stones = const [],
  }) {
    final grid = List.generate(size, (_) => List.filled(size, false));
    for (final stone in stones) {
      grid[stone.row][stone.col] = true;
    }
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

  static bool isSolvable(
    List<Arrow> arrows,
    int size, {
    List<Stone> stones = const [],
  }) {
    final occupied = occupancyFrom(arrows, size, stones: stones);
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
  static List<Arrow> escapable(
    List<Arrow> arrows,
    int size, {
    List<Stone> stones = const [],
  }) {
    final occupied = occupancyFrom(arrows, size, stones: stones);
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
