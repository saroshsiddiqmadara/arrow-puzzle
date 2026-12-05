import 'package:flutter/foundation.dart';

import 'arrow.dart';
import 'levels.dart';
import 'puzzle_generator.dart';

enum GameStatus { playing, won, lost }

/// What one tap did to the board.
enum TapResult { escaped, chipped, blocked, ignored }

/// Holds one board and every tap made on it.
class GameController extends ChangeNotifier {
  GameController(this.spec, {Puzzle? overridePuzzle})
    : puzzle =
          overridePuzzle ??
          PuzzleGenerator.generate(
            size: spec.size,
            seed: spec.seed,
            mask: spec.mask,
            difficulty: spec.difficulty,
            stones: spec.stones,
            cracked: spec.cracked,
            doubleHeaded: spec.doubleHeaded,
          ) {
    _resetBoard(puzzle);
    _lives = spec.lives;
    _hints = spec.hints;
  }

  final LevelSpec spec;
  final Puzzle puzzle;

  static const int maxUndos = 3;

  /// Grid value for a stone: never an arrow id, and never null, so lanes see
  /// it as blocked.
  static const int _stoneCell = -1;

  late List<List<int?>> _grid;
  late List<Arrow> _arrows;
  final List<Arrow> _flying = [];
  final List<_Snapshot> _history = [];
  final Set<int> _chipped = {};

  int _lives = 0;
  int _hints = 0;
  int _mistakes = 0;
  int _moves = 0;
  int _undosLeft = maxUndos;
  GameStatus _status = GameStatus.playing;
  int? _hintId;
  int? _blockedId;

  List<List<int?>> get grid => _grid;
  List<Arrow> get arrows => List.unmodifiable(_arrows);
  List<Arrow> get flying => List.unmodifiable(_flying);
  List<Stone> get stones => puzzle.stones;
  int get lives => _lives;
  int get hints => _hints;
  int get mistakes => _mistakes;
  int get moves => _moves;
  int get remaining => _arrows.length;
  int get total => puzzle.arrows.length;
  int get size => puzzle.size;
  GameStatus get status => _status;
  int? get hintId => _hintId;
  int? get blockedId => _blockedId;
  int get undosLeft => _undosLeft;
  bool get canUndo =>
      _status == GameStatus.playing && _undosLeft > 0 && _history.isNotEmpty;

  /// True once the first tap has chipped this cracked arrow.
  bool isChipped(Arrow arrow) => _chipped.contains(arrow.id);

  int get stars {
    if (_status != GameStatus.won) return 0;
    if (_mistakes == 0) return 3;
    if (_mistakes == 1) return 2;
    return 1;
  }

  void _resetBoard(Puzzle source) {
    _grid = List.generate(spec.size, (_) => List<int?>.filled(spec.size, null));
    _arrows = [];
    for (final stone in source.stones) {
      _grid[stone.row][stone.col] = _stoneCell;
    }
    for (final a in source.arrows) {
      _arrows.add(a);
      _grid[a.row][a.col] = a.id;
    }
    _flying.clear();
    _chipped.clear();
  }

  Arrow? arrowById(int id) {
    for (final a in _arrows) {
      if (a.id == id) return a;
    }
    for (final a in _flying) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// True when nothing stands between the arrow and the edge, in its own
  /// direction or — for a double-headed arrow — the one behind it.
  bool canEscape(Arrow arrow) =>
      _laneClear(arrow, arrow.dir) ||
      (arrow.isDoubleHeaded && _laneClear(arrow, arrow.dir.opposite));

  bool _laneClear(Arrow arrow, ArrowDir dir) {
    var r = arrow.row + dir.dr;
    var c = arrow.col + dir.dc;
    while (r >= 0 && r < spec.size && c >= 0 && c < spec.size) {
      if (_grid[r][c] != null) return false;
      r += dir.dr;
      c += dir.dc;
    }
    return true;
  }

  /// The direction a double-headed arrow would actually leave in.
  ArrowDir escapeDirFor(Arrow arrow) {
    if (arrow.isDoubleHeaded && !_laneClear(arrow, arrow.dir)) {
      return arrow.dir.opposite;
    }
    return arrow.dir;
  }

  /// Returns true when the tap cleared the arrow, false when it was blocked.
  bool tap(Arrow arrow) => tapArrow(arrow) != TapResult.blocked;

  /// The full outcome, so the view can pick a sound and an animation.
  TapResult tapArrow(Arrow arrow) {
    if (_status != GameStatus.playing) return TapResult.ignored;

    if (canEscape(arrow)) {
      // A cracked arrow chips on the first clear tap and leaves on the second.
      if (arrow.isCracked && !_chipped.contains(arrow.id)) {
        _chipped.add(arrow.id);
        _hintId = null;
        notifyListeners();
        return TapResult.chipped;
      }

      if (_undosLeft > 0) {
        _history.add(
          _Snapshot(
            arrows: List.of(_arrows),
            lives: _lives,
            mistakes: _mistakes,
            moves: _moves,
            chipped: Set.of(_chipped),
          ),
        );
        if (_history.length > maxUndos) _history.removeAt(0);
      }
      _grid[arrow.row][arrow.col] = null;
      _arrows.removeWhere((a) => a.id == arrow.id);
      _chipped.remove(arrow.id);
      _flying.add(
        arrow.isDoubleHeaded
            ? Arrow(
                id: arrow.id,
                row: arrow.row,
                col: arrow.col,
                dir: escapeDirFor(arrow),
                kind: arrow.kind,
              )
            : arrow,
      );
      _moves++;
      _hintId = null;
      notifyListeners();
      return TapResult.escaped;
    }

    _lives = (_lives - 1).clamp(0, 99);
    _mistakes++;
    _blockedId = arrow.id;
    notifyListeners();
    return TapResult.blocked;
  }

  void clearBlockedHighlight() {
    if (_blockedId == null) return;
    _blockedId = null;
    notifyListeners();
  }

  /// Called by the view once an escaping arrow has left the screen.
  void finishFlight(Arrow arrow) {
    _flying.removeWhere((a) => a.id == arrow.id);
    if (_arrows.isEmpty && _flying.isEmpty && _status == GameStatus.playing) {
      _status = GameStatus.won;
    }
    notifyListeners();
  }

  void lose() {
    if (_status != GameStatus.playing) return;
    _status = GameStatus.lost;
    notifyListeners();
  }

  /// Puts hearts back after a lost run. Mistakes are kept on purpose.
  void revive({int hearts = 1}) {
    if (_status != GameStatus.lost) return;
    _lives = hearts.clamp(1, spec.lives);
    _status = GameStatus.playing;
    _blockedId = null;
    notifyListeners();
  }

  /// Highlights one safe arrow and spends a free hint.
  bool useHint() {
    if (_status != GameStatus.playing || _hints <= 0) return false;
    if (!_highlightSafeArrow()) return false;
    _hints--;
    notifyListeners();
    return true;
  }

  /// Highlights a safe arrow without touching the free-hint count. Used after
  /// the player pays with a wallet hint or coins.
  bool revealHint() {
    if (_status != GameStatus.playing) return false;
    if (!_highlightSafeArrow()) return false;
    notifyListeners();
    return true;
  }

  bool _highlightSafeArrow() {
    final safe = _arrows.where(canEscape).toList();
    if (safe.isEmpty) return false;
    safe.sort((a, b) => (a.row * 100 + a.col).compareTo(b.row * 100 + b.col));
    _hintId = safe.first.id;
    return true;
  }

  void clearHint() {
    if (_hintId == null) return;
    _hintId = null;
    notifyListeners();
  }

  /// Steps one successful move back. Three per attempt.
  bool undo() {
    if (!canUndo) return false;
    final snap = _history.removeLast();
    _arrows = List.of(snap.arrows);
    _lives = snap.lives;
    _mistakes = snap.mistakes;
    _moves = snap.moves;
    _chipped
      ..clear()
      ..addAll(snap.chipped);
    _undosLeft--;
    _grid = List.generate(spec.size, (_) => List<int?>.filled(spec.size, null));
    for (final stone in puzzle.stones) {
      _grid[stone.row][stone.col] = _stoneCell;
    }
    for (final a in _arrows) {
      _grid[a.row][a.col] = a.id;
    }
    _flying.clear();
    _hintId = null;
    _blockedId = null;
    notifyListeners();
    return true;
  }

  void restart() {
    _resetBoard(puzzle);
    _lives = spec.lives;
    _hints = spec.hints;
    _mistakes = 0;
    _moves = 0;
    _undosLeft = maxUndos;
    _history.clear();
    _status = GameStatus.playing;
    _hintId = null;
    _blockedId = null;
    notifyListeners();
  }
}

class _Snapshot {
  const _Snapshot({
    required this.arrows,
    required this.lives,
    required this.mistakes,
    required this.moves,
    required this.chipped,
  });

  final List<Arrow> arrows;
  final int lives;
  final int mistakes;
  final int moves;
  final Set<int> chipped;
}
