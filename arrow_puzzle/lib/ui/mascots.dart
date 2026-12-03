/// Illustrations for each world's mascot.
///
/// One character per world, drawn from the same art set so the cast stays
/// consistent. Portraits are square head-and-shoulders crops; bodies are full
/// figures with transparent backgrounds.
library;

class Mascots {
  const Mascots._();

  static const int count = 10;

  /// Head-and-shoulders portrait, 512×512, transparent background.
  static String portrait(int world) =>
      'assets/mascots/w${world.clamp(0, count - 1)}_portrait.png';

  /// Full figure, 900px tall, transparent background.
  static String body(int world) =>
      'assets/mascots/w${world.clamp(0, count - 1)}_body.png';

  /// The whole cast, including the alternates, used as the celebration avatar.
  static const int castCount = 20;

  static String cast(int index) =>
      'assets/mascots/cast/c${(index % castCount).toString().padLeft(2, '0')}.png';
}
