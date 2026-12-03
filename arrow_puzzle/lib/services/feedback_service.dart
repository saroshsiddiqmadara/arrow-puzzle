import 'package:flutter/services.dart';

import 'app_state.dart';

/// Haptics that respect the player's settings toggle.
class FeedbackService {
  FeedbackService._();

  static void tap() {
    if (!AppState.instance.hapticsOn) return;
    HapticFeedback.selectionClick();
  }

  static void button() {
    if (!AppState.instance.hapticsOn) return;
    HapticFeedback.lightImpact();
  }

  static void bump() {
    if (!AppState.instance.hapticsOn) return;
    HapticFeedback.mediumImpact();
  }

  static void win() {
    if (!AppState.instance.hapticsOn) return;
    HapticFeedback.heavyImpact();
  }
}
