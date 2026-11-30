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

  double get angle => switch (this) {
    ArrowDir.up => 0,
    ArrowDir.right => math.pi / 2,
    ArrowDir.down => math.pi,
    ArrowDir.left => -math.pi / 2,
  };
}

@immutable
class Arrow {
  const Arrow({
    required this.id,
    required this.row,
    required this.col,
    required this.dir,
  });

  final int id;
  final int row;
  final int col;
  final ArrowDir dir;

  @override
  String toString() => 'Arrow($id @ $row,$col ${dir.name})';
}

@immutable
class Puzzle {
  const Puzzle({required this.size, required this.arrows, this.mask});

  final int size;
  final List<Arrow> arrows;
  final BoardMask? mask;
}
