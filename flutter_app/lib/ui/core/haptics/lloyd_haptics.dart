import 'dart:async';

import 'package:flutter/services.dart';

/// Centralized, subtle tactile vibration vocabulary gated by user preference in `/appearance`.
abstract final class LloydHaptics {
  static bool enabled = true;

  static void selection() {
    if (!enabled) return;
    unawaited(HapticFeedback.selectionClick());
  }

  static void tap() {
    if (!enabled) return;
    unawaited(HapticFeedback.lightImpact());
  }

  static void confirm() {
    if (!enabled) return;
    unawaited(HapticFeedback.mediumImpact());
  }

  static void warning() {
    if (!enabled) return;
    unawaited(HapticFeedback.heavyImpact());
  }
}
