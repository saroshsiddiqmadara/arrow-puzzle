// ignore_for_file: avoid_print
import 'package:arrow_puzzle/game/shapes.dart';

void main() {
  for (final shape in BoardShape.values) {
    if (shape == BoardShape.full) continue;
    for (final size in [7, 9]) {
      final mask = BoardMask.of(shape, size);
      print('${shape.name} $size (${mask.count} cells)');
      for (var r = 0; r < size; r++) {
        final row = [
          for (var c = 0; c < size; c++) mask.at(r, c) ? '#' : '.',
        ].join();
        print('  $row');
      }
    }
  }
}
