import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'shapes.dart';

/// The four escape directions. [dr] / [dc] give the row / column step.
enum ArrowDir {
  up(-1, 0),
  right(0, 1),
  down(1, 0),
  left(0, -1);

  const ArrowDir(this.dr, this.dc);

  final int dr;
  final int dc;

  ArrowDir get opposite => switch (this) {
    ArrowDir.up => ArrowDir.down,
    ArrowDir.right => ArrowDir.left,
    ArrowDir.down => ArrowDir.up,
    ArrowDir.left => ArrowDir.right,
  };

  double get angle => switch (this) {
    ArrowDir.up => 0,
    ArrowDir.right => math.pi / 2,
    ArrowDir.down => math.pi,
    ArrowDir.left => -math.pi / 2,
  };
}

/// Special arrows that change how a tap reads.
///
/// [cracked] needs two taps to leave; the first only chips it and never costs
/// a heart. [doubleHeaded] can also leave through the direction behind it.
enum ArrowKind { plain, cracked, doubleHeaded }

@immutable
class Arrow {
  const Arrow({
    required this.id,
    required this.row,
    required this.col,
    required this.dir,
    this.kind = ArrowKind.plain,
  });

  final int id;
  final int row;
  final int col;
  final ArrowDir dir;
  final ArrowKind kind;

  bool get isCracked => kind == ArrowKind.cracked;
  bool get isDoubleHeaded => kind == ArrowKind.doubleHeaded;

  Arrow withKind(ArrowKind value) =>
      Arrow(id: id, row: row, col: col, dir: dir, kind: value);

  @override
  String toString() => 'Arrow($id @ $row,$col ${dir.name} ${kind.name})';
}

/// A permanent block that arrows can never pass and never remove.
@immutable
class Stone {
  const Stone(this.row, this.col);

  final int row;
  final int col;
}

@immutable
class Puzzle {
  const Puzzle({
    required this.size,
    required this.arrows,
    this.mask,
    this.stones = const [],
  });

  final int size;
  final List<Arrow> arrows;
  final BoardMask? mask;
  final List<Stone> stones;
}
