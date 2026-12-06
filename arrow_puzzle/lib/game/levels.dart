import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import 'shapes.dart';

export 'shapes.dart';

/// A themed group of 100 levels with its own colour and milestone silhouette.
@immutable
class World {
  const World({
    required this.index,
    required this.name,
    required this.tagline,
    required this.accent,
    required this.shape,
  });

  final int index;
  final String name;
  final String tagline;
  final Color accent;
  final BoardShape shape;

  int get firstLevel => index * LevelSpec.levelsPerWorld + 1;
  int get lastLevel => firstLevel + LevelSpec.levelsPerWorld - 1;
  String get numberLabel => 'World ${index + 1}';
}

/// One playable board: its number, grid size and deterministic seed.
@immutable
class LevelSpec {
  const LevelSpec({
    required this.number,
    required this.size,
    required this.seed,
    this.world = 0,
    this.indexInWorld = 0,
    this.shape = BoardShape.full,
    this.lives = 3,
    this.hints = 2,
    this.difficulty = 0.7,
    this.isDaily = false,
    this.isDuel = false,
    this.cracked = false,
    this.doubleHeaded = false,
    this.stones = 0,
  });

  final int number;
  final int size;
  final int seed;
  final int world;
  final int indexInWorld;
  final BoardShape shape;
  final int lives;
  final int hints;

  /// How often the generator points an arrow at the busiest lane instead of
  /// picking at random. 0 is the old easy board, 1 is the meanest it gets.
  final double difficulty;
  final bool isDaily;
  final bool isDuel;

  /// Boards from level 15 on mix in arrows that need two taps.
  final bool cracked;

  /// Boards from level 45 on mix in arrows that also exit backwards.
  final bool doubleHeaded;

  /// Permanent blocks that appear from level 105 on.
  final int stones;

  /// True once the board teaches more than the basic tap.
  bool get hasSpecialArrows => cracked || doubleHeaded || stones > 0;

  bool get isShaped => shape != BoardShape.full;
  World get worldInfo => LevelSpec.worlds[world.clamp(0, worldCount - 1)];
  BoardMask get mask => BoardMask.of(shape, size);
  String get label => isDaily
      ? 'Daily challenge'
      : isDuel
      ? 'Duel'
      : 'Level $number';

  static const int levelsPerWorld = 100;
  static const int worldCount = 10;
  static const int totalLevels = levelsPerWorld * worldCount;

  static const List<World> worlds = [
    World(
      index: 0,
      name: 'First Steps',
      tagline: 'Small boards, clear lanes.',
      accent: Color(0xFFE0663F),
      shape: BoardShape.diamond,
    ),
    World(
      index: 1,
      name: 'Paper Garden',
      tagline: 'Cross-shaped boards wake up.',
      accent: Color(0xFF4F8A6D),
      shape: BoardShape.cross,
    ),
    World(
      index: 2,
      name: 'Ink Wells',
      tagline: 'Rings and quiet corridors.',
      accent: Color(0xFF5566A8),
      shape: BoardShape.ring,
    ),
    World(
      index: 3,
      name: 'Heart Chamber',
      tagline: 'Boards with a heartbeat.',
      accent: Color(0xFFB85C7A),
      shape: BoardShape.heart,
    ),
    World(
      index: 4,
      name: 'Bone Vault',
      tagline: 'Hollow eyes, tight paths.',
      accent: Color(0xFF5B6B7C),
      shape: BoardShape.skull,
    ),
    World(
      index: 5,
      name: 'Crown Hall',
      tagline: 'Royal lanes and sharp points.',
      accent: Color(0xFFB98825),
      shape: BoardShape.crown,
    ),
    World(
      index: 6,
      name: 'Star Atlas',
      tagline: 'Five points of pure patience.',
      accent: Color(0xFF7A5CA8),
      shape: BoardShape.star,
    ),
    World(
      index: 7,
      name: 'Deep Fold',
      tagline: 'Diamonds in the dark.',
      accent: Color(0xFF3F7D6B),
      shape: BoardShape.diamond,
    ),
    World(
      index: 8,
      name: 'Labyrinth',
      tagline: 'Rings within rings.',
      accent: Color(0xFFA8763E),
      shape: BoardShape.ring,
    ),
    World(
      index: 9,
      name: 'Grand Finale',
      tagline: 'Every shape, one last climb.',
      accent: Color(0xFF2A3550),
      shape: BoardShape.crown,
    ),
  ];

  static int _baseSize(int world) =>
      const [7, 7, 8, 8, 9, 9, 9, 9, 9, 9][world.clamp(0, 9)];

  /// Boards start big and only get bigger. A world opens two cells wider than
  /// the one before it and finishes at the top of the range.
  static int sizeFor({required int world, required int indexInWorld}) {
    var size = _baseSize(world);
    if (indexInWorld > 33) size++;
    if (indexInWorld > 66) size++;
    return size.clamp(4, 9);
  }

  /// How hard the arrows are to read, independent of board size. Level 1 is
  /// the onboarding board; the next nine climb fast, and from level 11 every
  /// board sits at the mean end of the generator's range.
  static double difficultyFor({required int world, required int indexInWorld}) {
    final global = world * levelsPerWorld + indexInWorld;
    if (global <= 10) {
      return (0.42 + (global - 1) * 0.055).clamp(0.42, 0.95);
    }
    final base = 0.88 + world * 0.006;
    final index = indexInWorld.clamp(1, levelsPerWorld);
    final climb = (index - 1) / (levelsPerWorld - 1) * 0.10;
    return (base + climb).clamp(0.0, 0.995);
  }

  /// A silhouette only plays as a puzzle when its arms are wide enough to
  /// block each other. Thin ones at small sizes open with half the board free.
  static bool _fits(BoardShape shape, int size) => switch (shape) {
    BoardShape.full => true,
    BoardShape.cross => size >= 9,
    BoardShape.star => size >= 8,
    _ => size >= 7,
  };

  static const List<BoardShape> _varietyShapes = [
    BoardShape.diamond,
    BoardShape.cross,
    BoardShape.ring,
    BoardShape.heart,
    BoardShape.crown,
    BoardShape.star,
    BoardShape.skull,
  ];

  static LevelSpec forLevel(int level) {
    final global = level.clamp(1, totalLevels);
    final world = (global - 1) ~/ levelsPerWorld;
    final index = (global - 1) % levelsPerWorld + 1;
    final size = global == 1
        ? 4
        : global <= 10
        ? 7
        : sizeFor(world: world, indexInWorld: index);

    // Level 1 is the only square board in the game. Every level after it is
    // shaped, rotating through the silhouettes; each tenth level wears its
    // world's own shape.
    BoardShape shape = BoardShape.full;
    if (global > 1) {
      if (index % 10 == 0) {
        shape = worlds[world].shape;
      } else {
        final options = [
          for (final candidate in _varietyShapes)
            if (_fits(candidate, size)) candidate,
        ];
        shape = options.isEmpty
            ? worlds[world].shape
            : options[(global - 2) % options.length];
      }
      // A silhouette too thin at this size would play as an easy board.
      if (BoardMask.of(shape, size).count < 12) shape = BoardShape.full;
    }

    final cracked = global >= 15;
    final doubleHeaded = global >= 45;
    final stones = global >= 105 ? (size >= 8 ? 2 : 1) : 0;

    return LevelSpec(
      number: global,
      world: world,
      indexInWorld: index,
      size: size,
      seed: global * 104729 + world * 7919,
      shape: shape,
      hints: global <= 10 ? 3 : 2,
      difficulty: difficultyFor(world: world, indexInWorld: index),
      cracked: cracked,
      doubleHeaded: doubleHeaded,
      stones: stones,
    );
  }

  static LevelSpec daily(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final key = day.year * 10000 + day.month * 100 + day.day;
    return LevelSpec(
      number: 0,
      size: 6,
      seed: key ^ 0x0A3D,
      lives: 3,
      hints: 2,
      isDaily: true,
    );
  }

  static LevelSpec duel({int? seed}) {
    return LevelSpec(
      number: 0,
      size: 6,
      seed: seed ?? (DateTime.now().millisecondsSinceEpoch & 0x7FFFFF),
      lives: 3,
      hints: 0,
      isDuel: true,
    );
  }

  static World worldOf(int level) =>
      worlds[((level.clamp(1, totalLevels) - 1) ~/ levelsPerWorld)];

  static String dailyKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static const List<String> monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String prettyDate(DateTime date) =>
      '${monthNames[date.month - 1]} ${date.day}, ${date.year}';
}
