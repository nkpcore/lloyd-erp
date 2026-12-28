import 'package:flutter/widgets.dart';

/// System navigation-bar-aware bottom clearance helper (per flutter-ui-essentials).
/// Keeps scrollable lists extending cleanly beneath the floating navbar & gesture pill.
class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key, this.extra = 0, this.minimum = 16});

  final double extra;
  final double minimum;

  static double of(
    BuildContext context, {
    double minimum = 16,
    double extra = 0,
  }) {
    final viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    final base = viewPadding > minimum ? viewPadding : minimum;
    return base + extra;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: of(context, minimum: minimum, extra: extra));
  }
}
