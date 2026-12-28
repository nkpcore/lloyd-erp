import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/attendance_models.dart';
import '../../../domain/use_cases/attendance_change_detector.dart';
import '../../core/providers.dart';

class CalendarState {
  CalendarState({
    DateTime? visibleMonth,
    DateTime? selectedDate,
    this.highlightedRecordId,
    this.searchQuery = '',
    this.statusFilter = 'all',
  })  : visibleMonth = visibleMonth ?? DateTime(DateTime.now().year, DateTime.now().month),
        selectedDate = selectedDate ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  final DateTime visibleMonth;
  final DateTime selectedDate;
  final String? highlightedRecordId;
  final String searchQuery;
  final String statusFilter;

  String get monthPrefix {
    final m = visibleMonth.month.toString().padLeft(2, '0');
    return '${visibleMonth.year}-$m';
  }

  String get selectedDateKey => formatDateKey(selectedDate);

  static String formatDateKey(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  CalendarState copyWith({
    DateTime? visibleMonth,
    DateTime? selectedDate,
    String? highlightedRecordId,
    bool clearHighlight = false,
    String? searchQuery,
    String? statusFilter,
  }) {
    return CalendarState(
      visibleMonth: visibleMonth ?? this.visibleMonth,
      selectedDate: selectedDate ?? this.selectedDate,
      highlightedRecordId: clearHighlight ? null : (highlightedRecordId ?? this.highlightedRecordId),
      searchQuery: searchQuery ?? this.searchQuery,
      statusFilter: statusFilter ?? this.statusFilter,
    );
  }
}

class CalendarViewModel extends Notifier<CalendarState> {
  @override
  CalendarState build() => CalendarState();

  void previousMonth() {
    state = state.copyWith(
      visibleMonth: DateTime(state.visibleMonth.year, state.visibleMonth.month - 1),
    );
  }

  void nextMonth() {
    state = state.copyWith(
      visibleMonth: DateTime(state.visibleMonth.year, state.visibleMonth.month + 1),
    );
  }

  void selectDate(DateTime date, {String? highlightRecordId}) {
    final normalized = DateTime(date.year, date.month, date.day);
    state = state.copyWith(
      visibleMonth: DateTime(date.year, date.month),
      selectedDate: normalized,
      highlightedRecordId: highlightRecordId,
      clearHighlight: highlightRecordId == null,
    );
  }

  void goToToday({DateTime? now}) {
    selectDate(now ?? DateTime.now());
  }

  void clearFilters() {
    state = state.copyWith(searchQuery: '', statusFilter: 'all');
  }

  void jumpToDateString(String? rawDate, {String? recordId}) {
    if (rawDate == null || rawDate.trim().isEmpty) return;
    final clean = rawDate.trim();
    if (clean.contains('T') && RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(clean)) {
      final utc = DateTime.tryParse(clean);
      if (utc != null) {
        final istDate = DateTime.tryParse(AttendanceChangeDetector.toIstDateString(utc.toUtc()));
        if (istDate != null) {
          selectDate(istDate, highlightRecordId: recordId);
          return;
        }
      }
    }
    if (clean.length < 10) return;
    final parsed = DateTime.tryParse(clean.substring(0, 10));
    if (parsed != null) {
      selectDate(parsed, highlightRecordId: recordId);
    }
  }

  void setSearchQuery(String q) => state = state.copyWith(searchQuery: q);
  void setStatusFilter(String status) => state = state.copyWith(statusFilter: status);
}

final calendarViewModelProvider =
    NotifierProvider<CalendarViewModel, CalendarState>(CalendarViewModel.new);

final monthSummariesStreamProvider =
    StreamProvider.autoDispose.family<Map<String, DayCalendarSummary>, String>((ref, monthPrefix) {
  return ref.watch(attendanceRepositoryProvider).watchMonthSummaries(monthPrefix);
});

final selectedDateLogsStreamProvider =
    StreamProvider.autoDispose.family<List<AttendanceRecord>, String>((ref, dateKey) {
  return ref.watch(attendanceRepositoryProvider).watchLogsForDate(dateKey);
});

final searchLogsStreamProvider = StreamProvider.autoDispose<List<AttendanceRecord>>((ref) {
  final cal = ref.watch(calendarViewModelProvider);
  return ref.watch(attendanceRepositoryProvider).watchSearchLogs(
        query: cal.searchQuery,
        statusFilter: cal.statusFilter,
      );
});
