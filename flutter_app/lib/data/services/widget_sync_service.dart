import 'dart:io';

import 'package:home_widget/home_widget.dart';

import '../../domain/models/attendance_models.dart';

enum MiniWidgetTint {
  pearl('pearl', 'Pearl'),
  mint('mint', 'Mint'),
  amber('amber', 'Amber'),
  sky('sky', 'Sky'),
  obsidian('obsidian', 'Obsidian');

  const MiniWidgetTint(this.id, this.label);
  final String id;
  final String label;

  static MiniWidgetTint fromId(String? id) => MiniWidgetTint.values.firstWhere(
        (e) => e.id == id,
        orElse: () => MiniWidgetTint.pearl,
      );
}

class MiniWidgetStyle {
  const MiniWidgetStyle({
    this.tint = MiniWidgetTint.pearl,
    this.showDot = true,
    this.showBar = true,
    this.showRefresh = true,
    this.showDecimal = false,
  });

  final MiniWidgetTint tint;
  final bool showDot;
  final bool showBar;
  final bool showRefresh;
  final bool showDecimal;

  MiniWidgetStyle copyWith({
    MiniWidgetTint? tint,
    bool? showDot,
    bool? showBar,
    bool? showRefresh,
    bool? showDecimal,
  }) {
    return MiniWidgetStyle(
      tint: tint ?? this.tint,
      showDot: showDot ?? this.showDot,
      showBar: showBar ?? this.showBar,
      showRefresh: showRefresh ?? this.showRefresh,
      showDecimal: showDecimal ?? this.showDecimal,
    );
  }
}

/// Pushes minimal verified attendance state & glass-gradient tint config to Android widget.
class WidgetSyncService {
  static const String _androidProviderName = 'com.lloyd.attendance.widget.AttendanceWidgetProvider';

  Future<MiniWidgetStyle> loadStyle() async {
    if (!Platform.isAndroid) return const MiniWidgetStyle();
    try {
      final tintId = await HomeWidget.getWidgetData<String>('mini_widget_tint', defaultValue: 'pearl');
      final showDot = await HomeWidget.getWidgetData<bool>('mini_widget_show_dot', defaultValue: true);
      final showBar = await HomeWidget.getWidgetData<bool>('mini_widget_show_bar', defaultValue: true);
      final showRefresh = await HomeWidget.getWidgetData<bool>('mini_widget_show_refresh', defaultValue: true);
      final showDecimal = await HomeWidget.getWidgetData<bool>('mini_widget_show_decimal', defaultValue: false);
      return MiniWidgetStyle(
        tint: MiniWidgetTint.fromId(tintId),
        showDot: showDot ?? true,
        showBar: showBar ?? true,
        showRefresh: showRefresh ?? true,
        showDecimal: showDecimal ?? false,
      );
    } on Exception {
      return const MiniWidgetStyle();
    }
  }

  Future<void> saveStyle(MiniWidgetStyle style) async {
    if (!Platform.isAndroid) return;
    await HomeWidget.saveWidgetData<String>('mini_widget_tint', style.tint.id);
    await HomeWidget.saveWidgetData<bool>('mini_widget_show_dot', style.showDot);
    await HomeWidget.saveWidgetData<bool>('mini_widget_show_bar', style.showBar);
    await HomeWidget.saveWidgetData<bool>('mini_widget_show_refresh', style.showRefresh);
    await HomeWidget.saveWidgetData<bool>('mini_widget_show_decimal', style.showDecimal);
    await HomeWidget.updateWidget(qualifiedAndroidName: _androidProviderName);
  }

  Future<bool> requestPinWidget() async {
    if (!Platform.isAndroid) return false;
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported() ?? false;
      if (!supported) return false;
      await HomeWidget.requestPinWidget(qualifiedAndroidName: _androidProviderName);
      return true;
    } on Exception {
      return false;
    }
  }

  Future<void> pushSnapshot({
    required OverallAttendance overall,
    int targetGoal = 75,
    String? syncStatus,
  }) async {
    if (!Platform.isAndroid) return;

    final safeGoal = targetGoal.clamp(0, 100);
    final health = AttendanceHealth.fromPercentage(
      overall.percentage,
      borderlineThreshold: (safeGoal - 5).clamp(0, 100).toDouble(),
      healthyThreshold: safeGoal.toDouble(),
    );
    final progressPct = (overall.percentage.numericValue ?? 0.0).round().clamp(0, 100);

    await HomeWidget.saveWidgetData<String>('percentage_display', overall.percentage.displayValue);
    await HomeWidget.saveWidgetData<String>('health_level', health.name);
    await HomeWidget.saveWidgetData<int>('widget_progress_pct', progressPct);
    await HomeWidget.saveWidgetData<int>('goal_pct', safeGoal);

    await HomeWidget.updateWidget(qualifiedAndroidName: _androidProviderName);
  }
}
