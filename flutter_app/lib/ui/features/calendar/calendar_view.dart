import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/erp_api_service.dart';
import '../../../domain/models/attendance_models.dart';
import '../../core/haptics/lloyd_haptics.dart';
import '../../core/theme/lloyd_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shared_widgets.dart';
import '../dashboard/dashboard_view_model.dart';
import 'calendar_view_model.dart';

/// Editorial month heatmap calendar with crisp mineral dot markers,
/// hairline-ruled day ledger, and cross-semester search sheet.
class CalendarView extends ConsumerStatefulWidget {
  const CalendarView({super.key, this.initialDate, this.initialRecordId});

  final String? initialDate;
  final String? initialRecordId;

  @override
  ConsumerState<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends ConsumerState<CalendarView> {
  static const List<String> _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    if (widget.initialDate != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(calendarViewModelProvider.notifier).jumpToDateString(
              widget.initialDate,
              recordId: widget.initialRecordId,
            );
      });
    }
  }

  void _openSearchSheet() {
    LloydHaptics.tap();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CrossSemesterSearchSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cal = ref.watch(calendarViewModelProvider);
    final dash = ref.watch(dashboardViewModelProvider);
    final monthAsync = ref.watch(monthSummariesStreamProvider(cal.monthPrefix));
    final dayLogsAsync = ref.watch(selectedDateLogsStreamProvider(cal.selectedDateKey));
    final tokens = context.surfaceTokens;
    final colors = context.attendanceColors;

    final summaries = monthAsync.value ?? const <String, DayCalendarSummary>{};
    var monthPresent = 0;
    var monthAbsent = 0;
    for (final s in summaries.values) {
      monthPresent += s.presentCount;
      monthAbsent += s.absentCount;
    }

    final firstOfMonth = DateTime(cal.visibleMonth.year, cal.visibleMonth.month, 1);
    final daysInMonth = DateTime(cal.visibleMonth.year, cal.visibleMonth.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday - 1;
    final now = DateTime.now();
    final todayKey = CalendarState.formatDateKey(now);

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          IconButton(
            tooltip: 'Jump to today',
            onPressed: () {
              LloydHaptics.selection();
              ref.read(calendarViewModelProvider.notifier).selectDate(now);
            },
            icon: const Icon(Icons.today_rounded),
          ),
          IconButton(
            tooltip: 'Search all classes',
            onPressed: _openSearchSheet,
            icon: const Icon(Icons.search_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: tokens.ink,
        backgroundColor: tokens.plate,
        onRefresh: () => ref.read(dashboardViewModelProvider.notifier).refresh(),
        child: Scrollbar(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              6,
              20,
              BottomPadding.of(context, extra: 110),
            ),
            children: [
              if (!dash.overall.isHistoryComplete) ...[
                const OfflineNoticeBanner(
                  message: 'Partial history loaded. Older lectures beyond the sync cap may not appear.',
                ),
                const SizedBox(height: 12),
              ],
              // Architectural Month Heatmap Plate
              Container(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                decoration: BoxDecoration(
                  color: tokens.plate,
                  borderRadius: BorderRadius.circular(LloydBrand.radiusExtraLarge),
                  border: Border.all(color: tokens.hairline),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Previous month',
                          onPressed: () {
                            LloydHaptics.selection();
                            ref.read(calendarViewModelProvider.notifier).previousMonth();
                          },
                          icon: Icon(Icons.chevron_left_rounded, color: tokens.ink),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                DateFormat.yMMMM().format(cal.visibleMonth),
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      color: tokens.ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '$monthPresent present · $monthAbsent absent',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: tokens.inkMuted,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next month',
                          onPressed: () {
                            LloydHaptics.selection();
                            ref.read(calendarViewModelProvider.notifier).nextMonth();
                          },
                          icon: Icon(Icons.chevron_right_rounded, color: tokens.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: _weekdays
                          .map(
                            (d) => Expanded(
                              child: Center(
                                child: Text(
                                  d,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: tokens.inkMuted,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 6,
                        crossAxisSpacing: 6,
                      ),
                      itemCount: leadingBlanks + daysInMonth,
                      itemBuilder: (context, index) {
                        if (index < leadingBlanks) return const SizedBox.shrink();
                        final day = index - leadingBlanks + 1;
                        final date = DateTime(cal.visibleMonth.year, cal.visibleMonth.month, day);
                        final dateKey = CalendarState.formatDateKey(date);
                        final summary = summaries[dateKey];
                        final status = summary?.status ?? DayAttendanceStatus.noLectures;
                        final isSelected = dateKey == cal.selectedDateKey;
                        final isToday = dateKey == todayKey;

                        final dotColor = switch (status) {
                          DayAttendanceStatus.present => colors.healthy,
                          DayAttendanceStatus.absent => colors.critical,
                          DayAttendanceStatus.mixed => colors.borderline,
                          DayAttendanceStatus.noLectures => Colors.transparent,
                        };
                        final cellBg = isSelected
                            ? tokens.ink
                            : (status == DayAttendanceStatus.noLectures
                                ? Colors.transparent
                                : tokens.recessed);
                        final fg = isSelected ? tokens.canvas : tokens.ink;

                        return Semantics(
                          button: true,
                          selected: isSelected,
                          label: '${DateFormat.MMMd().format(date)}, ${status.name}',
                          child: Material(
                            color: cellBg,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                LloydHaptics.selection();
                                ref.read(calendarViewModelProvider.notifier).selectDate(date);
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? tokens.ink
                                        : (isToday ? tokens.hairlineStrong : Colors.transparent),
                                    width: isToday && !isSelected ? 1.4 : 1.0,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '$day',
                                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                            color: fg,
                                            fontWeight: isSelected || isToday ? FontWeight.w800 : FontWeight.w600,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                    ),
                                    const SizedBox(height: 3),
                                    if (status != DayAttendanceStatus.noLectures)
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: isSelected ? tokens.canvas : dotColor,
                                          shape: BoxShape.circle,
                                        ),
                                      )
                                    else
                                      const SizedBox(height: 5),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    Divider(color: tokens.hairline, height: 1),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        _LegendDot(color: colors.healthy, label: 'All present'),
                        _LegendDot(color: colors.borderline, label: 'Mixed'),
                        _LegendDot(color: colors.critical, label: 'Absent'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      DateFormat.yMMMMEEEEd().format(cal.selectedDate),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: tokens.ink,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _openSearchSheet,
                    icon: const Icon(Icons.filter_list_rounded, size: 17),
                    label: const Text('Filter'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: dayLogsAsync.when(
                  loading: () => const Column(
                    key: ValueKey('loading'),
                    children: [
                      SkeletonBlock(height: 66, radius: 14),
                      SizedBox(height: 8),
                      SkeletonBlock(height: 66, radius: 14),
                    ],
                  ),
                  error: (_, _) => const OfflineNoticeBanner(
                    key: ValueKey('err'),
                    message: 'Unable to load classes for this day.',
                  ),
                  data: (logs) {
                    if (logs.isEmpty) {
                      return const EmptyStateCard(
                        key: ValueKey('empty'),
                        icon: Icons.event_available_outlined,
                        title: 'No lectures marked',
                        subtitle: 'Tap another highlighted day or search across the full semester.',
                      );
                    }
                    return Container(
                      key: ValueKey(cal.selectedDateKey),
                      decoration: BoxDecoration(
                        color: tokens.plate,
                        borderRadius: BorderRadius.circular(LloydBrand.radiusLarge),
                        border: Border.all(color: tokens.hairline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < logs.length; i++) ...[
                            _LectureLogRow(
                              record: logs[i],
                              highlighted: widget.initialRecordId == logs[i].id.toString() ||
                                  cal.highlightedRecordId == logs[i].id.toString(),
                            ),
                            if (i < logs.length - 1)
                              Divider(color: tokens.hairline, height: 1, indent: 16, endIndent: 16),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.surfaceTokens.inkMuted),
        ),
      ],
    );
  }
}

class _LectureLogRow extends StatelessWidget {
  const _LectureLogRow({required this.record, this.highlighted = false});

  final AttendanceRecord record;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.surfaceTokens;
    final health = record.isPresent
        ? AttendanceHealth.healthy
        : (record.isAbsent ? AttendanceHealth.critical : AttendanceHealth.unrecorded);
    final label = record.normalizedStatusLabel;

    return Container(
      color: highlighted ? tokens.recessed : Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.subjectName.isNotEmpty ? record.subjectName : 'Unknown subject',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: tokens.ink),
                ),
                if ((record.lectureNo ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Lecture #${record.lectureNo}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                  ),
                ],
                if ((record.createdAt ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    ErpApiService.formatToIndianDate(record.createdAt!),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                        ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          StatusBadge(label: label, health: health, quiet: true),
        ],
      ),
    );
  }
}

class _CrossSemesterSearchSheet extends ConsumerWidget {
  const _CrossSemesterSearchSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cal = ref.watch(calendarViewModelProvider);
    final resultsAsync = ref.watch(searchLogsStreamProvider);
    final tokens = context.surfaceTokens;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (context, scrollCtrl) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Search all classes', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: cal.searchQuery,
                textInputAction: TextInputAction.search,
                onChanged: (v) => ref.read(calendarViewModelProvider.notifier).setSearchQuery(v),
                decoration: const InputDecoration(
                  hintText: 'Subject or date…',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final entry in [('all', 'All'), ('present', 'Present'), ('absent', 'Absent')])
                    ChoiceChip(
                      label: Text(entry.$2),
                      selected: cal.statusFilter == entry.$1,
                      onSelected: (_) {
                        LloydHaptics.selection();
                        ref.read(calendarViewModelProvider.notifier).setStatusFilter(entry.$1);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: resultsAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, _) => const Center(child: Text('Search failed.')),
                  data: (records) {
                    if (records.isEmpty) {
                      return const EmptyStateCard(
                        icon: Icons.search_off_rounded,
                        title: 'No matching lectures',
                        subtitle: 'Try another subject name or status filter.',
                      );
                    }
                    return ListView.separated(
                      controller: scrollCtrl,
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: records.length,
                      separatorBuilder: (_, _) => Divider(color: tokens.hairline, height: 1),
                      itemBuilder: (context, index) {
                        final rec = records[index];
                        return InkWell(
                          onTap: () {
                            LloydHaptics.tap();
                            ref.read(calendarViewModelProvider.notifier).jumpToDateString(
                                  rec.attendanceDate,
                                  recordId: rec.id.toString(),
                                );
                            Navigator.of(context).pop();
                          },
                          child: _LectureLogRow(record: rec),
                        );
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'Tap a class to jump to that date on the calendar.',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
